import re


WEIGHTS = {'degree': 30, 'field': 25, 'nationality': 20, 'academics': 15,
           'destination': 5, 'funding': 5}


def normalize(value):
    value = re.sub(r"[^\w ]", '', str(value or '').casefold()).strip()
    aliases = {'bachelors': 'bachelor', 'masters': 'master', 'pakistani': 'pakistan',
               'uk': 'united kingdom', 'usa': 'united states', 'us': 'united states'}
    return aliases.get(value, value)


def membership(value, allowed):
    if not value or not allowed:
        return None
    return 'any' in map(normalize, allowed) or normalize(value) in map(normalize, allowed)


def evaluate_rule(profile, rule):
    if rule.get('verificationStatus') != 'verified':
        return None
    kind = rule.get('type')
    if kind == 'degree':
        return membership(profile.get('targetDegree'), rule.get('values'))
    if kind == 'field':
        result = membership(profile.get('fieldOfStudy'), rule.get('values'))
        return None if result is False and rule.get('complete') is False else result
    if kind == 'nationality':
        return membership(profile.get('nationality'), rule.get('values'))
    if kind == 'academics':
        if rule.get('educationLevel') and normalize(profile.get('currentEducationLevel')) != normalize(rule['educationLevel']):
            return None
        score, scale = profile.get('cgpa'), profile.get('cgpaScale')
        if score is None or scale is None or scale != rule.get('scale'):
            return None
        minimum = rule.get('minimum')
        return None if minimum is None else score >= minimum
    if kind == 'language':
        if normalize(profile.get('englishTest')) != normalize(rule.get('test')):
            return None
        score = profile.get('englishScore')
        return None if score is None or rule.get('minimum') is None else score >= rule['minimum']
    return None


def match_scholarship(profile, scholarship):
    matched, failed, unknown = [], [], []
    mandatory_failure = mandatory_unknown = False
    factors = {}
    for rule in scholarship.get('eligibility', {}).values():
        result = evaluate_rule(profile, rule)
        kind = rule.get('type')
        factors.setdefault(kind, []).append(result)
        reason = rule.get('description', kind)
        if result is True:
            matched.append(reason)
        elif result is False:
            failed.append(reason)
            mandatory_failure |= rule.get('mandatory', True)
        else:
            unknown.append(reason)
            mandatory_unknown |= rule.get('mandatory', True)
    for kind in ('degree', 'field', 'nationality', 'academics'):
        if kind not in factors:
            unknown.append(f'{kind.capitalize()} requirements are unknown.')
            mandatory_unknown = True
    outcomes = {kind: False if False in values else None if None in values else True
                for kind, values in factors.items()}
    countries = scholarship.get('hostCountries', [])
    preferred = profile.get('preferredCountries') or []
    funding = scholarship.get('fundingType')
    preference = profile.get('fundingPreference')
    outcomes['destination'] = (any(membership(country, countries) for country in preferred)
                               if preferred and countries else None)
    outcomes['funding'] = (normalize(preference) in ('any', normalize(funding))
                           if preference and funding and funding != 'unknown' else None)
    for kind in ('destination', 'funding'):
        result = outcomes[kind]
        reason = f'{kind.capitalize()} preference: ' + ('matches' if result is True else 'differs' if result is False else 'unknown')
        (matched if result is True else failed if result is False else unknown).append(reason)
    assessable = sum(weight for factor, weight in WEIGHTS.items() if outcomes.get(factor) is not None)
    earned = sum(weight for factor, weight in WEIGHTS.items() if outcomes.get(factor) is True)
    status = ('Does not meet requirements' if mandatory_failure else 'Needs review'
              if mandatory_unknown or not assessable else 'Meets known requirements')
    return {'scholarship': scholarship, 'match_score': int(earned * 100 / assessable + .5) if assessable else None,
            'earned_points': earned, 'assessable_points': assessable, 'evidence_coverage': assessable,
            'eligibility_status': status, 'matched_reasons': matched, 'failed_reasons': failed,
            'unknown_reasons': unknown}


def rank_matches(profile, scholarships):
    results = [match_scholarship(profile, scholarship) for scholarship in scholarships]
    return sorted(results, key=lambda r: (r['eligibility_status'] == 'Does not meet requirements',
                                         -(r['match_score'] if r['match_score'] is not None else -1),
                                         -r['evidence_coverage'], r['scholarship']['title'].casefold()))


def search_catalog(records, q='', country='', degree='', field='', funding='', deadline_status='', sort='title'):
    result = []
    for record in records:
        if not record.get('isActive', True):
            continue
        if q and q.casefold() not in (record['title'] + ' ' + record['provider'] + ' ' + record['description']).casefold():
            continue
        if any(value and not membership(value, record[key]) for value, key in
               [(country, 'hostCountries'), (degree, 'degreeLevels'), (field, 'fieldsOfStudy')]):
            continue
        if funding and normalize(funding) != normalize(record['fundingType']):
            continue
        if deadline_status and deadline_status != record['deadline']['status']:
            continue
        result.append(record)
    if sort == 'deadline':
        return sorted(result, key=lambda r: (r['deadline'].get('date') or '9999', r['title'].casefold()))
    return sorted(result, key=lambda r: r['title'].casefold())
