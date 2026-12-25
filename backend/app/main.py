import os

import firebase_admin
from firebase_admin import auth, firestore
from fastapi import Depends, FastAPI, HTTPException
from fastapi.middleware.cors import CORSMiddleware
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from google.auth.exceptions import DefaultCredentialsError
from google.api_core.exceptions import GoogleAPIError

from .matching import rank_matches, search_catalog
from .agent import AgentRequest, run_agent

app = FastAPI(title='Scholarship Scout')
app.add_middleware(CORSMiddleware, allow_origin_regex=r'http://(localhost|127\.0\.0\.1)(:\d+)?',
                   allow_methods=['GET', 'POST'], allow_headers=['Authorization', 'Content-Type'])
bearer = HTTPBearer(auto_error=False)
firebase_app = firebase_admin.initialize_app(options={
    'projectId': os.getenv('FIREBASE_PROJECT_ID', 'scholarship-scout-mazhar')
})


def database():
    return firestore.client(app=firebase_app)


def authenticated_uid(credentials: HTTPAuthorizationCredentials | None = Depends(bearer)):
    if credentials is None:
        raise HTTPException(401, 'Sign in required')
    try:
        return auth.verify_id_token(credentials.credentials, app=firebase_app)['uid']
    except (DefaultCredentialsError, GoogleAPIError, auth.CertificateFetchError):
        raise HTTPException(503, 'Firebase authentication service unavailable')
    except (auth.InvalidIdTokenError, ValueError):
        raise HTTPException(401, 'Invalid or expired ID token')


def catalog():
    try:
        return [{'id': doc.id, **doc.to_dict()} for doc in database().collection('scholarships').stream()]
    except (DefaultCredentialsError, GoogleAPIError):
        raise HTTPException(503, 'Scholarship catalog unavailable')


@app.get('/health')
def health():
    return {'status': 'ok'}


@app.get('/api/v1/scholarships')
def scholarships(q: str = '', country: str = '', degree: str = '', field: str = '',
                 funding: str = '', deadline_status: str = '', sort: str = 'title',
                 uid: str = Depends(authenticated_uid)):
    results = search_catalog(catalog(), q, country, degree, field, funding, deadline_status, sort)
    return {'scholarships': results, 'total': len(results)}


@app.get('/api/v1/scholarships/{scholarship_id}')
def scholarship_detail(scholarship_id: str, uid: str = Depends(authenticated_uid)):
    for record in catalog():
        if record['id'] == scholarship_id and record.get('isActive', True):
            return record
    raise HTTPException(404, 'Scholarship not found')


def student_profile(uid):
    try:
        profile = database().collection('users').document(uid).get().to_dict()
    except (DefaultCredentialsError, GoogleAPIError):
        raise HTTPException(503, 'Student profile unavailable')
    if not profile:
        raise HTTPException(404, 'Complete your student profile first')
    return profile


@app.get('/api/v1/matches')
def matches(q: str = '', country: str = '', degree: str = '', field: str = '',
            funding: str = '', deadline_status: str = '', uid: str = Depends(authenticated_uid)):
    profile = student_profile(uid)
    records = search_catalog(catalog(), q, country, degree, field, funding, deadline_status)
    results = rank_matches(profile, records)
    return {'matches': results, 'total': len(results)}


@app.post('/api/v1/agent/run')
def agent(request: AgentRequest, uid: str = Depends(authenticated_uid)):
    return run_agent(request, student_profile(uid), catalog())
