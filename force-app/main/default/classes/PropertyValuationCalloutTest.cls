@IsTest
private class PropertyValuationCalloutTest {

    // Mock: configurable status code and body
    private class ValuationMock implements HttpCalloutMock {
        private Integer statusCode;
        private String body;

        ValuationMock(Integer statusCode, String body) {
            this.statusCode = statusCode;
            this.body = body;
        }

        public HTTPResponse respond(HTTPRequest req) {
            HttpResponse res = new HttpResponse();
            res.setHeader('Content-Type', 'application/json');
            res.setStatusCode(statusCode);
            res.setBody(body);
            return res;
        }
    }

    // Test 1: Success, Estimated_Value__c is updated
    @IsTest
    static void testFetchAndUpdateSuccess() {
        Property__c p = TestDataFactory.createProperty();
        Test.setMock(HttpCalloutMock.class, new ValuationMock(200, '{"estimatedValue": 7500000}'));

        Test.startTest();
        PropertyValuationCallout.fetchAndUpdate(p.Id);
        Test.stopTest();

        Property__c after = [SELECT Estimated_Value__c FROM Property__c WHERE Id = :p.Id];
        System.assertEquals(7500000, after.Estimated_Value__c, 'Estimated value should be updated.');
    }

    // Test 2: Property with null optional fields still builds the endpoint
    @IsTest
     static void testPropertyWithMissingOptionalFields() {
        Property__c p = TestDataFactory.createProperty();
        p.Type__c = null;
        p.Territory__c = null;
        update p;
        Test.setMock(HttpCalloutMock.class, new ValuationMock(200, '{"estimatedValue": 123456}'));

        Test.startTest();
        PropertyValuationCallout.fetchAndUpdate(p.Id);
        Test.stopTest();

        Property__c after = [SELECT Estimated_Value__c FROM Property__c WHERE Id = :p.Id];
        System.assertEquals(123456, after.Estimated_Value__c);
    }

    // Test 3: Property not found
    @IsTest
    static void testPropertyNotFound() {
        Property__c p = TestDataFactory.createProperty();
        Id deletedId = p.Id;
        delete p;
        Test.setMock(HttpCalloutMock.class, new ValuationMock(200, '{"estimatedValue": 1}'));

        Boolean thrown = false;
        try {
            PropertyValuationCallout.fetchAndUpdate(deletedId);
        } catch (PropertyValuationCallout.ValuationException e) {
            thrown = true;
            System.assert(e.getMessage().contains('Property not found'));
        }
        System.assert(thrown, 'Expected ValuationException.');
    }

    // Test 4: Non-200 response
    @IsTest
    static void testApiReturnsError() {
        Property__c p = TestDataFactory.createProperty();
        Test.setMock(HttpCalloutMock.class, new ValuationMock(500, 'Server error'));

        Boolean thrown = false;
        Test.startTest();
        try {
            PropertyValuationCallout.fetchAndUpdate(p.Id);
        } catch (PropertyValuationCallout.ValuationException e) {
            thrown = true;
            System.assert(e.getMessage().contains('500'));
        }
        Test.stopTest();
        System.assert(thrown, 'Expected ValuationException for a 500 response.');
    }

    // Test 5: 200 response without estimatedValue
    @IsTest
    static void testResponseMissingEstimatedValue() {
        Property__c p = TestDataFactory.createProperty();
        Test.setMock(HttpCalloutMock.class, new ValuationMock(200, '{"other": 1}'));

        Boolean thrown = false;
        Test.startTest();
        try {
            PropertyValuationCallout.fetchAndUpdate(p.Id);
        } catch (PropertyValuationCallout.ValuationException e) {
            thrown = true;
            System.assert(e.getMessage().contains('No estimatedValue'));
        }
        Test.stopTest();
        System.assert(thrown, 'Expected ValuationException.');
    }

    // Test 6: The @future entry point swallows errors (does not throw)
    @IsTest
    static void testAsyncEntryPointHandlesFailure() {
        Property__c p = TestDataFactory.createProperty();
        Test.setMock(HttpCalloutMock.class, new ValuationMock(500, 'fail'));

        Test.startTest();
        PropertyValuationCallout.fetchAndUpdateAsync(p.Id);
        Test.stopTest();

        Property__c after = [SELECT Estimated_Value__c FROM Property__c WHERE Id = :p.Id];
        System.assertEquals(95000, after.Estimated_Value__c, 'Value unchanged after a failed callout.');
    }

    // Test 7: The @future entry point success path
    @IsTest
    static void testAsyncEntryPointSuccess() {
        Property__c p = TestDataFactory.createProperty();
        Test.setMock(HttpCalloutMock.class, new ValuationMock(200, '{"estimatedValue": 8800000}'));

        Test.startTest();
        PropertyValuationCallout.fetchAndUpdateAsync(p.Id);
        Test.stopTest();

        Property__c after = [SELECT Estimated_Value__c FROM Property__c WHERE Id = :p.Id];
        System.assertEquals(8800000, after.Estimated_Value__c);
    }

    // Test 8: parseEstimatedValue edge cases (@TestVisible)
    @IsTest
    static void testParseEstimatedValue() {
        System.assertEquals(null, PropertyValuationCallout.parseEstimatedValue(null), 'null body');
        System.assertEquals(null, PropertyValuationCallout.parseEstimatedValue(''), 'blank body');
        System.assertEquals(null, PropertyValuationCallout.parseEstimatedValue('[1,2,3]'), 'JSON array, not an object');
        System.assertEquals(null, PropertyValuationCallout.parseEstimatedValue('{"estimatedValue": null}'), 'null value');
        System.assertEquals(null, PropertyValuationCallout.parseEstimatedValue('{"x": 1}'), 'key missing');
        System.assertEquals(2500.50, PropertyValuationCallout.parseEstimatedValue('{"estimatedValue": 2500.50}'));
    }
}