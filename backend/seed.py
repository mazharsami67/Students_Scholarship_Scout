import argparse
import json
from datetime import datetime, timezone
from pathlib import Path
from urllib.parse import urlparse

from app.main import database


CATALOG = Path(__file__).resolve().parents[1] / 'data' / 'scholarships.json'


def load_catalog():
    records = json.loads(CATALOG.read_text(encoding='utf-8-sig'))
    if not 40 <= len(records) <= 50:
        raise ValueError('Expected 40–50 records')
    for key in ('id', 'title'):
        if len({r[key].casefold() for r in records}) != len(records):
            raise ValueError(f'Duplicate {key}')
    for record in records:
        required_fields = {'title', 'provider', 'hostCountries', 'degreeLevels', 'fieldsOfStudy',
                           'fundingType', 'fundingDescription', 'description', 'eligibility',
                           'requiredDocuments', 'deadline', 'applicationCycle', 'officialUrl',
                           'sourceUrls', 'lastReviewedAt', 'verificationStatus', 'reviewNotes', 'isActive'}
        if not required_fields <= record.keys():
            raise ValueError(f'Missing fields in {record["id"]}')
        if not record['degreeLevels'] or not set(record['degreeLevels']) <= {'Bachelor’s', 'Master’s', 'PhD'}:
            raise ValueError(f'Invalid degree levels in {record["id"]}')
        if record['verificationStatus'] not in ('verified', 'partial', 'unverified'):
            raise ValueError('Invalid catalog verification status')
        for url in [record['officialUrl'], *record['sourceUrls']]:
            parsed = urlparse(url)
            if parsed.scheme != 'https' or not parsed.netloc:
                raise ValueError(f'Invalid URL: {url}')
        if record['fundingType'] not in ('full', 'partial', 'other', 'unknown'):
            raise ValueError('Invalid funding type')
        if record['deadline']['status'] not in ('confirmed', 'closed', 'rolling', 'not_announced', 'unknown'):
            raise ValueError('Invalid deadline status')
        if record['deadline']['status'] == 'confirmed' and not record['deadline'].get('date'):
            raise ValueError('Confirmed deadline requires a published date')
        if record['deadline']['date']:
            datetime.fromisoformat(record['deadline']['date'])
        if record['lastReviewedAt']:
            datetime.fromisoformat(record['lastReviewedAt'])
        for rule in record['eligibility'].values():
            if rule['verificationStatus'] not in ('verified', 'unknown'):
                raise ValueError('Invalid rule verification')
            if rule.get('scale') is not None and not 0 <= rule['minimum'] <= rule['scale']:
                raise ValueError('Invalid grading scale')
    return records


def seed():
    records = load_catalog()
    db = database()
    collection = db.collection('scholarships')
    batch = db.batch()
    for record in records:
        data = dict(record)
        sid = data.pop('id')
        if data['lastReviewedAt']:
            data['lastReviewedAt'] = datetime.fromisoformat(data['lastReviewedAt']).replace(tzinfo=timezone.utc)
        batch.set(collection.document(sid), data)
    batch.commit()
    existing = {doc.id for doc in collection.stream()}
    if not {record['id'] for record in records} <= existing:
        raise RuntimeError('Catalog verification failed')
    print(f'Confirmed {len(records)} seeded records; {len(existing)} total catalog documents.')


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('--apply', action='store_true', help='Write validated catalog to Firestore')
    args = parser.parse_args()
    print(f'Validated {len(load_catalog())} scholarship records.')
    if args.apply:
        seed()
