from app.matching import match_scholarship, rank_matches, search_catalog
from app.main import authenticated_uid
from fastapi import HTTPException
from fastapi.security import HTTPAuthorizationCredentials
from app import main
from unittest.mock import MagicMock
import pytest
from seed import load_catalog


def rule(kind, values=None, **kwargs):
    return {'type': kind, 'values': values, 'verificationStatus': 'verified',
            'mandatory': True, 'description': kind, **kwargs}


def fixture():
    student = {'targetDegree': 'Master’s', 'fieldOfStudy': 'Computing', 'nationality': 'Pakistani',
               'cgpa': 3.5, 'cgpaScale': 4, 'preferredCountries': ['UK'], 'fundingPreference': 'Full'}
    scholarship = {'title': 'Example', 'hostCountries': ['United Kingdom'], 'fundingType': 'full',
                   'eligibility': {'degree': rule('degree', ['Master’s']), 'field': rule('field', ['Computing']),
                                   'nationality': rule('nationality', ['Pakistan']),
                                   'academics': rule('academics', minimum=3, scale=4)}}
    return student, scholarship


def test_all_pass():
    profile, scholarship = fixture()
    result = match_scholarship(profile, scholarship)
    assert result['match_score'] == 100 and result['evidence_coverage'] == 100
    assert result['eligibility_status'] == 'Meets known requirements'


def test_incomparable_and_missing():
    profile, scholarship = fixture()
    profile['cgpaScale'] = 5
    result = match_scholarship(profile, scholarship)
    assert result['match_score'] == 100 and result['evidence_coverage'] == 85
    assert result['eligibility_status'] == 'Needs review'
    assert match_scholarship({}, {'eligibility': {}})['match_score'] is None


def test_mandatory_failure_and_ranking():
    profile, scholarship = fixture()
    failed = {**scholarship, 'title': 'A failed', 'eligibility': {**scholarship['eligibility'], 'degree': rule('degree', ['PhD'])}}
    result = match_scholarship(profile, failed)
    assert result['match_score'] == 70 and result['eligibility_status'] == 'Does not meet requirements'
    assert rank_matches(profile, [failed, scholarship])[0]['scholarship'] == scholarship


def test_unknown_rule_and_preferences():
    profile, scholarship = fixture()
    scholarship['eligibility']['field']['verificationStatus'] = 'unknown'
    profile['fundingPreference'] = 'Partial'
    result = match_scholarship(profile, scholarship)
    assert result['earned_points'] == 70 and result['assessable_points'] == 75
    assert result['match_score'] == 93 and result['eligibility_status'] == 'Needs review'


def test_catalog_and_auth():
    records = load_catalog()
    assert len(records) == 45
    assert [r['id'] for r in search_catalog(records, q='USEFP', country='USA', degree='Master’s')] == ['fulbright']
    assert all(r['fundingType'] == 'partial' for r in search_catalog(records, funding='partial'))
    with pytest.raises(HTTPException) as error:
        authenticated_uid(None)
    assert error.value.status_code == 401


def test_verified_uid_controls_profile_lookup(monkeypatch):
    profile, scholarship = fixture()
    scholarship.update(id='example', provider='Provider', description='Example',
                       degreeLevels=['Master’s'], fieldsOfStudy=['Computing'],
                       deadline={'status': 'unknown'}, isActive=True)
    monkeypatch.setattr(main.auth, 'verify_id_token', lambda token, app: {'uid': 'verified-student'})
    uid = authenticated_uid(HTTPAuthorizationCredentials(scheme='Bearer', credentials='test-token'))
    db = MagicMock()
    users = db.collection.return_value
    users.document.return_value.get.return_value.to_dict.return_value = profile
    monkeypatch.setattr(main, 'database', lambda: db)
    monkeypatch.setattr(main, 'catalog', lambda: [scholarship])
    assert main.matches(uid=uid)['matches'][0]['match_score'] == 100
    users.document.assert_called_once_with('verified-student')
