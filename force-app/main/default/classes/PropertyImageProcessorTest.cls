@IsTest
private class PropertyImageProcessorTest {

    // Helper: set the image URL on a property
    private static Property__c propertyWithUrl(String url) {
        Property__c p = TestDataFactory.createProperty();
        p.Image_URL__c = url;
        update p;
        return p;
    }

    // Test 1: Valid https image URL is marked Valid
    @IsTest
    static void testValidUrlMarkedValid() {
        Property__c p = propertyWithUrl('https://example.com/house.jpg');

        Test.startTest();
        System.enqueueJob(new PropertyImageProcessor(new Set<Id>{ p.Id }));
        Test.stopTest();

        Property__c after = [SELECT Image_Status__c FROM Property__c WHERE Id = :p.Id];
        System.assertEquals('Valid', after.Image_Status__c);
    }

    // Test 2: Non-https URL is marked Invalid
    @IsTest
    static void testHttpUrlMarkedInvalid() {
        Property__c p = propertyWithUrl('http://example.com/house.jpg');

        Test.startTest();
        System.enqueueJob(new PropertyImageProcessor(new Set<Id>{ p.Id }));
        Test.stopTest();

        Property__c after = [SELECT Image_Status__c FROM Property__c WHERE Id = :p.Id];
        System.assertEquals('Invalid', after.Image_Status__c);
    }

    // Test 3: https URL that is not an image is marked Invalid
    @IsTest
    static void testNonImageUrlMarkedInvalid() {
        Property__c p = propertyWithUrl('https://example.com/brochure.pdf');

        Test.startTest();
        System.enqueueJob(new PropertyImageProcessor(new Set<Id>{ p.Id }));
        Test.stopTest();

        Property__c after = [SELECT Image_Status__c FROM Property__c WHERE Id = :p.Id];
        System.assertEquals('Invalid', after.Image_Status__c);
    }

    // Test 4: Blank URL is marked Invalid
    @IsTest
    static void testBlankUrlMarkedInvalid() {
        Property__c p = propertyWithUrl(null);

        Test.startTest();
        System.enqueueJob(new PropertyImageProcessor(new Set<Id>{ p.Id }));
        Test.stopTest();

        Property__c after = [SELECT Image_Status__c FROM Property__c WHERE Id = :p.Id];
        System.assertEquals('Invalid', after.Image_Status__c);
    }

    // Test 5: Status already correct, so no update is needed (covers the skip branch)
    @IsTest
    static void testStatusAlreadyCorrectIsSkipped() {
        Property__c p = propertyWithUrl('https://example.com/house.png');
        p.Image_Status__c = 'Valid';
        update p;

        Test.startTest();
        System.enqueueJob(new PropertyImageProcessor(new Set<Id>{ p.Id }));
        Test.stopTest();

        Property__c after = [SELECT Image_Status__c FROM Property__c WHERE Id = :p.Id];
        System.assertEquals('Valid', after.Image_Status__c);
    }

    // Test 6: Bulk, 200 properties in one job
    @IsTest
    static void testBulk200Properties() {
        List<Property__c> properties = new List<Property__c>();
        for (Integer i = 0; i < 200; i++) {
            properties.add(new Property__c(
                Name = 'Bulk Property ' + i, Price__c = 100000, Area__c = 1200,
                Estimated_Value__c = 95000, Type__c = 'Apartment',
                Status__c = 'Available', Territory__c = 'kothrud',
                Agent__c = UserInfo.getUserId(),
                Image_URL__c = 'https://example.com/p' + i + '.jpg'
            ));
        }
        insert properties;

        Set<Id> ids = new Map<Id, Property__c>(properties).keySet();

        Test.startTest();
        System.enqueueJob(new PropertyImageProcessor(ids));
        Test.stopTest();

        System.assertEquals(200,
            [SELECT COUNT() FROM Property__c WHERE Image_Status__c = 'Valid']);
    }

    // Test 7: isValidImageUrl directly (@TestVisible)
    @IsTest
    static void testIsValidImageUrl() {
        System.assertEquals(true,  PropertyImageProcessor.isValidImageUrl('https://x.com/a.JPG'), 'uppercase extension');
        System.assertEquals(true,  PropertyImageProcessor.isValidImageUrl('  https://x.com/a.webp?size=large  '), 'query string and spaces');
        System.assertEquals(true,  PropertyImageProcessor.isValidImageUrl('https://x.com/a.gif#top'), 'fragment');
        System.assertEquals(true,  PropertyImageProcessor.isValidImageUrl('https://x.com/a.jpeg'));
        System.assertEquals(false, PropertyImageProcessor.isValidImageUrl('https://x.com/a.bmp'), 'unsupported type');
        System.assertEquals(false, PropertyImageProcessor.isValidImageUrl('ftp://x.com/a.jpg'), 'not https');
        System.assertEquals(false, PropertyImageProcessor.isValidImageUrl(''), 'blank');
        System.assertEquals(false, PropertyImageProcessor.isValidImageUrl(null), 'null');
    }
}