public with sharing class PropertyValuationCallout {

    // Named Credential name + path. Change the path to match the real API.
    @TestVisible private static final String ENDPOINT = 'callout:PropertyValuationAPI/valuation';
    private static final Integer TIMEOUT_MS = 20000;

    public class ValuationException extends Exception {}

    // Triggers and flows must use this async entry point,
    // because callouts aren't allowed in the same transaction as a save.
    @future(callout=true)
    public static void fetchAndUpdateAsync(Id propertyId) {
        try {
            fetchAndUpdate(propertyId);
        } catch (Exception e) {
            System.debug(LoggingLevel.ERROR, 'Valuation callout failed for ' + propertyId + ': ' + e.getMessage());
        }
    }

    public static void fetchAndUpdate(Id propertyId) {
        List<Property__c> props = [
            SELECT Id, Type__c, Area__c, Territory__c, Estimated_Value__c
            FROM Property__c
            WHERE Id = :propertyId
            LIMIT 1
        ];
        if (props.isEmpty()) {
            throw new ValuationException('Property not found: ' + propertyId);
        }
        Property__c prop = props[0];

        HttpRequest req = new HttpRequest();
        req.setEndpoint(buildEndpoint(prop));
        req.setMethod('GET');
        req.setHeader('Accept', 'application/json');
        req.setTimeout(TIMEOUT_MS);

        HttpResponse res = new Http().send(req);

        if (res.getStatusCode() != 200) {
            throw new ValuationException(
                'Valuation API returned ' + res.getStatusCode() + ': ' + res.getStatus()
            );
        }

        Decimal estimate = parseEstimatedValue(res.getBody());
        if (estimate == null) {
            throw new ValuationException('No estimatedValue in response: ' + res.getBody());
        }

        prop.Estimated_Value__c = estimate;
        update prop;
    }

    private static String buildEndpoint(Property__c prop) {
        List<String> params = new List<String>();
        params.add('propertyId=' + EncodingUtil.urlEncode(String.valueOf(prop.Id), 'UTF-8'));
        if (prop.Type__c != null) {
            params.add('type=' + EncodingUtil.urlEncode(prop.Type__c, 'UTF-8'));
        }
        if (prop.Area__c != null) {
            params.add('areaSqFt=' + String.valueOf(prop.Area__c));
        }
        if (prop.Territory__c != null) {
            params.add('territory=' + EncodingUtil.urlEncode(prop.Territory__c, 'UTF-8'));
        }
        return ENDPOINT + '?' + String.join(params, '&');
    }

    @TestVisible
    private static Decimal parseEstimatedValue(String body) {
        if (String.isBlank(body)) {
            return null;
        }
        Object parsed = JSON.deserializeUntyped(body);
        if (!(parsed instanceof Map<String, Object>)) {
            return null;
        }
        Object value = ((Map<String, Object>) parsed).get('estimatedValue');
        if (value == null) {
            return null;
        }
        return Decimal.valueOf(String.valueOf(value));
    }
}