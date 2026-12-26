import json

import pytest
from fastapi import HTTPException
from pydantic import ValidationError

from app import agent, main
from seed import load_catalog


@pytest.fixture
def records():
    return load_catalog()


@pytest.fixture
def profile():
    return {'fullName': 'Private Name', 'targetDegree': 'Master’s', 'fieldOfStudy': 'Computing',
            'nationality': 'Pakistan', 'achievements': 'Built a student project', 'careerGoals': 'Research'}


def test_quick_tools_never_call_model(monkeypatch, profile, records):
    monkeypatch.setattr(agent, 'gemini_text', lambda *a, **k: pytest.fail('Unexpected Gemini call'))
    assert len(agent.TOOLS) == 4
    search = agent.run_agent(agent.AgentRequest(action='search_scholarships', query='Fulbright'), profile, records)
    assert search['result']['total'] == 1
    eligibility = agent.run_agent(agent.AgentRequest(action='check_eligibility', scholarship_id='fulbright'), profile, records)
    assert eligibility['result']['eligibility_status'] == 'Needs review'
    checklist = agent.run_agent(agent.AgentRequest(action='generate_checklist', scholarship_id='fulbright'), profile, records)
    groups = {item['group'] for item in checklist['result']['items']}
    assert groups == {'Officially required', 'Recommended preparation', 'Verify with provider'}
    assert checklist['execution_summary'][0]['status'] == 'completed'


def test_consent_and_minimal_student_context(monkeypatch, profile, records):
    mock_calls = []
    monkeypatch.setattr(agent, 'gemini_text', lambda prompt, **k: mock_calls.append(prompt) or 'I hope to pursue research.')
    request = agent.AgentRequest(action='draft_sop', scholarship_id='fulbright')
    with pytest.raises(HTTPException) as error:
        agent.run_agent(request, profile, records)
    assert error.value.status_code == 403 and not mock_calls
    request.consent_to_generate = True
    result = agent.run_agent(request, profile, records)
    assert result['result']['draft'] == 'I hope to pursue research.'
    assert 'Private Name' not in mock_calls[0] and 'Built a student project' in mock_calls[0]


def test_natural_routing_validates_before_execution(monkeypatch, profile, records):
    calls = []
    plan = {'steps': [{'action': 'check_eligibility', 'scholarship_id': 'fulbright'},
                      {'action': 'generate_checklist', 'scholarship_id': 'fulbright'}]}
    monkeypatch.setattr(agent, 'gemini_text', lambda prompt, **k: calls.append(prompt) or json.dumps(plan))
    request = agent.AgentRequest(action='natural_language', message='Check eligibility and documents')
    with pytest.raises(HTTPException) as error:
        agent.run_agent(request, profile, records)
    assert error.value.status_code == 403 and not calls
    request.consent_to_route = True
    result = agent.run_agent(request, profile, records)
    assert len(result['result']['steps']) == 2
    assert 'Private Name' not in calls[0] and 'Built a student project' not in calls[0]
    plan['steps'].append({'action': 'draft_sop', 'scholarship_id': 'fulbright'})
    monkeypatch.setitem(agent.TOOLS, 'check_eligibility', lambda *a: pytest.fail('Invalid plan executed'))
    with pytest.raises(HTTPException) as error:
        agent.run_agent(request, profile, records)
    assert error.value.status_code == 403


@pytest.mark.parametrize('plan', [
    {'steps': [{'action': 'delete_user'}]},
    {'steps': [{'action': 'search_scholarships'}] * 4},
    {'steps': [{'action': 'draft_sop', 'scholarship_id': 'fulbright', 'consent_to_generate': True}]},
    {'steps': [{'action': 'check_eligibility', 'scholarship_id': 'not-a-real-program'}]},
    {'steps': [{'action': 'search_scholarships', 'filters': {'unsupported': 'x'}}]},
])
def test_reject_invalid_model_arguments(monkeypatch, profile, records, plan):
    monkeypatch.setattr(agent, 'gemini_text', lambda *a, **k: json.dumps(plan))
    request = agent.AgentRequest(action='natural_language', message='Help', consent_to_route=True, consent_to_generate=True)
    with pytest.raises(HTTPException) as error:
        agent.run_agent(request, profile, records)
    assert error.value.status_code == 422


def test_invalid_client_parameters_and_provider_failure(monkeypatch, profile, records):
    with pytest.raises(ValidationError):
        agent.AgentRequest(action='draft_sop', scholarship_id='fulbright', consent_to_generate='true')
    with pytest.raises(ValidationError):
        agent.AgentRequest(action='check_eligibility', scholarship_id='../../users')
    with pytest.raises(ValidationError):
        agent.AgentRequest(action='draft_sop', scholarship_id='fulbright', word_limit=5000)
    monkeypatch.setenv('GEMINI_API_KEY', 'fake-key')
    def fail(**kwargs):
        raise RuntimeError('Sensitive provider response')
    monkeypatch.setattr(agent.genai, 'Client', fail)
    with pytest.raises(HTTPException) as error:
        agent.gemini_text('Test')
    assert error.value.status_code == 503 and 'Sensitive' not in error.value.detail


def test_agent_endpoint_loads_verified_owner(monkeypatch, profile, records):
    seen = []
    monkeypatch.setattr(main, 'student_profile', lambda student: seen.append(student.uid) or profile)
    monkeypatch.setattr(main, 'catalog', lambda student: records)
    response = main.agent(agent.AgentRequest(action='search_scholarships', query='Fulbright'), student=main.AuthenticatedStudent('verified-uid', 'test-token'))
    assert seen == ['verified-uid'] and response['result']['total'] == 1


def test_sequence_preserves_completed_steps_when_gemini_fails(monkeypatch, profile, records):
    plan = {'steps': [{'action': 'check_eligibility', 'scholarship_id': 'fulbright'},
                      {'action': 'draft_sop', 'scholarship_id': 'fulbright'},
                      {'action': 'generate_checklist', 'scholarship_id': 'fulbright'}]}
    def model(prompt, *, json_output=False):
        if json_output:
            return json.dumps(plan)
        raise HTTPException(503, 'Gemini unavailable')
    monkeypatch.setattr(agent, 'gemini_text', model)
    result = agent.run_agent(agent.AgentRequest(action='natural_language', message='Help apply',
                             consent_to_route=True, consent_to_generate=True), profile, records)
    assert len(result['result']['steps']) == 1
    assert [step['status'] for step in result['execution_summary']] == ['completed', 'failed', 'skipped']
