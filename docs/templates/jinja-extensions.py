from datetime import datetime
import re

def strftime_filter(value, fmt):
    if value.endswith('Z'):
        value = value[:-1] + '+00:00'

    return datetime.fromisoformat(value).strftime(fmt)

def normative_level_filter(value):
    levels = re.findall(r'\*(SHALL NOT|MUST NOT|SHOULD NOT|SHALL|MUST|SHOULD|MAY|OPTIONAL)\*', value)
    if len(levels) != 1:
        raise ValueError(f'Expected exactly one normative level, found {len(levels)}')

    return levels[0]

def verification_method_filter(value):
    methods = {'Test', 'Analysis', 'Inspection', 'Demonstration', 'CI Verification Gate'}
    if value not in methods:
        raise ValueError(f'Unsupported verification method: {value}')

    return value

def traceability_disposition_filter(value, rationale, has_activity):
    if has_activity:
        if value:
            raise ValueError('A requirement with a verification activity cannot have an exclusion disposition')
        return 'Traced'

    if not value:
        return 'Untraced'

    dispositions = {'Not claimed', 'Not applicable', 'Unresolved'}
    if value not in dispositions:
        raise ValueError(f'Unsupported verification disposition: {value}')
    if not rationale or not rationale.strip():
        raise ValueError(f'The {value} disposition requires a rationale')

    return value

filters = {
    'strftime': strftime_filter,
    'normative_level': normative_level_filter,
    'verification_method': verification_method_filter,
    'traceability_disposition': traceability_disposition_filter,
}
