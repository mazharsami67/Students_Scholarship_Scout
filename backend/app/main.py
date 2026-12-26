import base64
import json
import ntpath
import os
from contextlib import asynccontextmanager
from dataclasses import dataclass, field
from functools import lru_cache
from urllib.parse import quote

import firebase_admin
import requests
from firebase_admin import auth, credentials as firebase_credentials, firestore
from fastapi import Depends, FastAPI, HTTPException
from fastapi.middleware.cors import CORSMiddleware
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from google.auth.credentials import AnonymousCredentials
from google.auth.exceptions import DefaultCredentialsError
from google.api_core.exceptions import GoogleAPIError
from starlette.concurrency import run_in_threadpool

from .matching import rank_matches, search_catalog
from .agent import AgentRequest, run_agent

DEFAULT_ALLOWED_ORIGINS = (
    'https://scholarship-scout-mazhar.web.app,'
    'https://scholarship-scout-mazhar.firebaseapp.com'
)


def parse_allowed_origins(raw: str | None = None) -> list[str]:
    source = DEFAULT_ALLOWED_ORIGINS if raw is None else raw
    origins = [origin.strip().rstrip('/') for origin in source.split(',') if origin.strip()]
    if '*' in origins:
        raise RuntimeError('Wildcard CORS (*) is not allowed; configure explicit origins in ALLOWED_ORIGINS.')
    return origins


def load_firebase_credential():
    raw_secret = (os.getenv('FIREBASE_SERVICE_ACCOUNT_JSON') or '').strip()
    if raw_secret:
        try:
            payload = raw_secret
            if not payload.startswith('{'):
                payload = base64.b64decode(payload).decode('utf-8')
            info = json.loads(payload)
            if not isinstance(info, dict):
                raise ValueError('Expected JSON object')
            return firebase_credentials.Certificate(info)
        except Exception:
            raise RuntimeError(
                'Invalid FIREBASE_SERVICE_ACCOUNT_JSON configuration; '
                'expected valid Firebase service-account JSON.'
            ) from None
    cred_path = (os.getenv('GOOGLE_APPLICATION_CREDENTIALS') or '').strip()
    if cred_path:
        if os.name != 'nt' and ntpath.splitdrive(cred_path)[0]:
            raise RuntimeError('GOOGLE_APPLICATION_CREDENTIALS must not use a Windows file path.')
        if not os.path.isfile(cred_path):
            raise RuntimeError('GOOGLE_APPLICATION_CREDENTIALS secret file was not found.')
        try:
            return firebase_credentials.Certificate(cred_path)
        except Exception:
            raise RuntimeError('Invalid Firebase service-account file in GOOGLE_APPLICATION_CREDENTIALS.') from None
    return None


@asynccontextmanager
async def lifespan(_app):
    # ADC discovery can time out on local workstations; probe once before serving requests.
    await run_in_threadpool(read_database)
    yield


app = FastAPI(title='Scholarship Scout', lifespan=lifespan)
app.add_middleware(
    CORSMiddleware,
    allow_origins=parse_allowed_origins(os.getenv('ALLOWED_ORIGINS')),
    allow_origin_regex=r'http://(localhost|127\.0\.0\.1)(:\d+)?',
    allow_methods=['GET', 'POST'],
    allow_headers=['Authorization', 'Content-Type'],
)
bearer = HTTPBearer(auto_error=False)
project_id = os.getenv('FIREBASE_PROJECT_ID', 'scholarship-scout-mazhar')
firebase_app = firebase_admin.initialize_app(load_firebase_credential(), options={'projectId': project_id})
# ID token verification only uses Google's public signing certificates. This app has no
# privileged credential and is never used for Firestore writes or user administration.
verifier_app = firebase_admin.initialize_app(AnonymousCredentials(), options={'projectId': project_id},
                                             name='id-token-verifier')


@dataclass(frozen=True)
class AuthenticatedStudent:
    uid: str
    token: str = field(repr=False)


def database():
    return firestore.client(app=firebase_app)


@lru_cache(maxsize=1)
def read_database():
    try:
        return database()
    except DefaultCredentialsError:
        return None


def authenticated_student(credentials: HTTPAuthorizationCredentials | None = Depends(bearer)):
    if credentials is None:
        raise HTTPException(401, 'Sign in required')
    try:
        uid = auth.verify_id_token(credentials.credentials, app=verifier_app)['uid']
        return AuthenticatedStudent(uid, credentials.credentials)
    except (DefaultCredentialsError, GoogleAPIError, auth.CertificateFetchError):
        raise HTTPException(503, 'Firebase authentication service unavailable')
    except (auth.InvalidIdTokenError, ValueError):
        raise HTTPException(401, 'Invalid or expired ID token')


def decode_fields(fields):
    def decode(value):
        if 'nullValue' in value:
            return None
        if 'integerValue' in value:
            return int(value['integerValue'])
        if 'doubleValue' in value:
            return float(value['doubleValue'])
        for key in ('stringValue', 'booleanValue', 'timestampValue'):
            if key in value:
                return value[key]
        if 'arrayValue' in value:
            return [decode(item) for item in value['arrayValue'].get('values', [])]
        if 'mapValue' in value:
            return decode_fields(value['mapValue'].get('fields', {}))
        raise ValueError('Unsupported Firestore field')
    return {key: decode(value) for key, value in fields.items()}


def firestore_read(student, path, params=None):
    # Read-only fallback when ADC is unavailable. Firestore evaluates the existing
    # student ownership rules using the very same cryptographically verified ID token.
    url = f'https://firestore.googleapis.com/v1/projects/{quote(project_id, safe="")}/databases/(default)/documents/{path}'
    try:
        response = requests.get(url, headers={'Authorization': f'Bearer {student.token}'},
                                params=params, timeout=15)
        if response.status_code == 404:
            return None
        if response.status_code == 401:
            raise HTTPException(401, 'Sign in again')
        if response.status_code == 403:
            raise HTTPException(403, 'Firestore access denied')
        response.raise_for_status()
        return response.json()
    except (requests.RequestException, ValueError):
        raise HTTPException(503, 'Firestore service unavailable') from None


def catalog(student):
    db = read_database()
    try:
        if db is not None:
            return [{**doc.to_dict(), 'id': doc.id} for doc in db.collection('scholarships').stream()]
        records = []
        params = {'pageSize': 100}
        try:
            while True:
                page = firestore_read(student, 'scholarships', params)
                if page is None:
                    raise HTTPException(503, 'Scholarship catalog unavailable')
                records.extend({**decode_fields(doc.get('fields', {})), 'id': doc['name'].rsplit('/', 1)[-1]}
                               for doc in page.get('documents', []))
                if not page.get('nextPageToken'):
                    return records
                params['pageToken'] = page['nextPageToken']
        except (KeyError, TypeError, ValueError):
            raise HTTPException(503, 'Scholarship catalog data unavailable') from None
    except GoogleAPIError:
        raise HTTPException(503, 'Scholarship catalog unavailable')


@app.get('/health')
def health():
    return {'status': 'ok'}


@app.get('/api/v1/scholarships')
def scholarships(q: str = '', country: str = '', degree: str = '', field: str = '',
                 funding: str = '', deadline_status: str = '', sort: str = 'title',
                 student: AuthenticatedStudent = Depends(authenticated_student)):
    results = search_catalog(catalog(student), q, country, degree, field, funding, deadline_status, sort)
    return {'scholarships': results, 'total': len(results)}


@app.get('/api/v1/scholarships/{scholarship_id}')
def scholarship_detail(scholarship_id: str, student: AuthenticatedStudent = Depends(authenticated_student)):
    for record in catalog(student):
        if record['id'] == scholarship_id and record.get('isActive', True):
            return record
    raise HTTPException(404, 'Scholarship not found')


def student_profile(student):
    db = read_database()
    try:
        if db is not None:
            profile = db.collection('users').document(student.uid).get().to_dict()
        else:
            document = firestore_read(student, f'users/{quote(student.uid, safe="")}')
            try:
                profile = decode_fields(document.get('fields', {})) if document else None
            except (KeyError, TypeError, ValueError):
                raise HTTPException(503, 'Student profile data unavailable') from None
    except GoogleAPIError:
        raise HTTPException(503, 'Student profile unavailable')
    if not profile:
        raise HTTPException(404, 'Complete your student profile first')
    return profile


@app.get('/api/v1/matches')
def matches(q: str = '', country: str = '', degree: str = '', field: str = '',
            funding: str = '', deadline_status: str = '', student: AuthenticatedStudent = Depends(authenticated_student)):
    profile = student_profile(student)
    records = search_catalog(catalog(student), q, country, degree, field, funding, deadline_status)
    results = rank_matches(profile, records)
    return {'matches': results, 'total': len(results)}


@app.post('/api/v1/agent/run')
def agent(request: AgentRequest, student: AuthenticatedStudent = Depends(authenticated_student)):
    return run_agent(request, student_profile(student), catalog(student))
