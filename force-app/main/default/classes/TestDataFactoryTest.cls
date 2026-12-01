@IsTest
private class TestDataFactoryTest {

    @IsTest
    static void testCreateBuyer() {

        Test.startTest();
        Buyer__c buyer = TestDataFactory.createBuyer();
        Test.stopTest();

        System.assertNotEquals(
            null,
            buyer.Id,
            'Buyer should be created successfully.'
        );

        System.assertEquals(
            'Test Buyer',
            buyer.Name
        );
    }

    @IsTest
    static void testCreateProperty() {

        Test.startTest();
        Property__c property = TestDataFactory.createProperty();
        Test.stopTest();

        System.assertNotEquals(
            null,
            property.Id,
            'Property should be created successfully.'
        );

        System.assertEquals('Apartment', property.Type__c);
        System.assertEquals('Available', property.Status__c);
        System.assertEquals('kothrud', property.Territory__c);
    }
}