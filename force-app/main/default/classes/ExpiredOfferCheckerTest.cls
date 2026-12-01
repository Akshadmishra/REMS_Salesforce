@IsTest
private class ExpiredOfferCheckerTest {

    // Helper: property + buyer, returns the property
    private static Property__c setupProperty() {
        return TestDataFactory.createProperty();
    }

    // Test 1: Expired 'Submitted' offer is marked Expired; future offer is untouched
    @IsTest
    static void testExpiredOfferMarkedExpired() {
        Property__c property = setupProperty();
        Buyer__c buyer = TestDataFactory.createBuyer();

        Offer__c expired = TestDataFactory.createOffer(property.Id, buyer.Id, 100000);
        Offer__c future  = TestDataFactory.createOffer(property.Id, buyer.Id, 100000);

        // Offers are created with a future expiry date; push one into the past
        expired.Expiry_Date__c = Date.today().addDays(-1);
        update expired;

        Test.startTest();
        new ExpiredOfferChecker().execute(null);
        Test.stopTest();

        System.assertEquals('Expired',
            [SELECT Status__c FROM Offer__c WHERE Id = :expired.Id].Status__c,
            'Past-dated Submitted offer should be Expired.');
        System.assertEquals('Submitted',
            [SELECT Status__c FROM Offer__c WHERE Id = :future.Id].Status__c,
            'Future-dated offer should be untouched.');
    }

    // Test 2: Expired offer that is NOT 'Submitted' is left alone
    @IsTest
    static void testNonSubmittedOfferIgnored() {
        Property__c property = setupProperty();
        Buyer__c buyer = TestDataFactory.createBuyer();

        Offer__c offer = TestDataFactory.createOffer(property.Id, buyer.Id, 100000);
        offer.Status__c = 'Rejected'; // use any other valid Status__c value from your picklist
        offer.Expiry_Date__c = Date.today().addDays(-5);
        update offer;

        Test.startTest();
        new ExpiredOfferChecker().execute(null);
        Test.stopTest();

        System.assertEquals('Rejected',
            [SELECT Status__c FROM Offer__c WHERE Id = :offer.Id].Status__c,
            'Only Submitted offers should be expired.');
    }

    // Test 3: Nothing to expire (covers the empty-list branch)
    @IsTest
    static void testNoExpiredOffers() {
        Property__c property = setupProperty();
        Buyer__c buyer = TestDataFactory.createBuyer();
        Offer__c offer = TestDataFactory.createOffer(property.Id, buyer.Id, 100000);

        Test.startTest();
        new ExpiredOfferChecker().execute(null);
        Test.stopTest();

        System.assertEquals('Submitted',
            [SELECT Status__c FROM Offer__c WHERE Id = :offer.Id].Status__c);
    }

    // Test 4: Scheduled through System.schedule
    @IsTest
    static void testScheduled() {
        Test.startTest();
        String jobId = System.schedule('Expired Offer Checker Test', '0 0 1 * * ?', new ExpiredOfferChecker());
        Test.stopTest();

        CronTrigger ct = [SELECT CronExpression FROM CronTrigger WHERE Id = :jobId];
        System.assertEquals('0 0 1 * * ?', ct.CronExpression);
    }

    // Test 5: Bulk, 200 expired offers
    @IsTest
    static void testBulk200ExpiredOffers() {
        Property__c property = setupProperty();
        Buyer__c buyer = TestDataFactory.createBuyer();

        List<Offer__c> offers = new List<Offer__c>();
        for (Integer i = 0; i < 200; i++) {
            offers.add(new Offer__c(
                Property__c = property.Id, Buyer__c = buyer.Id,
                Offer_Amount__c = 100000, Expiry_Date__c = Date.today().addDays(30),
                Status__c = 'Submitted'
            ));
        }
        insert offers;

        for (Offer__c o : offers) {
            o.Expiry_Date__c = Date.today().addDays(-1);
        }
        update offers;

        Test.startTest();
        new ExpiredOfferChecker().execute(null);
        Test.stopTest();

        System.assertEquals(200, [SELECT COUNT() FROM Offer__c WHERE Status__c = 'Expired']);
    }
}