@IsTest
private class OfferTriggerTest {

    // Test 1: Valid offer should be accepted
    @IsTest
    static void testValidOffer() {

        Property__c property = TestDataFactory.createProperty();
        Buyer__c buyer = TestDataFactory.createBuyer();

        Offer__c offer = new Offer__c(
            Property__c = property.Id,
            Buyer__c = buyer.Id,
            Offer_Amount__c = 100000,
            Expiry_Date__c = Date.today().addDays(30),
            Status__c = 'Submitted'
        );

        Test.startTest();
        insert offer;
        Test.stopTest();

        System.assertNotEquals(
            null,
            offer.Id,
            'A valid offer should be inserted.'
        );
    }

    // Test 2: Offer exactly at 110% should be accepted
    @IsTest
    static void testOfferAt110Percent() {

        Property__c property = TestDataFactory.createProperty();
        Buyer__c buyer = TestDataFactory.createBuyer();

        Offer__c offer = new Offer__c(
            Property__c = property.Id,
            Buyer__c = buyer.Id,
            Offer_Amount__c = 110000,
            Expiry_Date__c = Date.today().addDays(30),
            Status__c = 'Submitted'
        );

        Test.startTest();
        insert offer;
        Test.stopTest();

        System.assertNotEquals(
            null,
            offer.Id,
            'An offer exactly at 110% should be accepted.'
        );
    }

    // Test 3: Offer above 110% should be rejected
    @IsTest
    static void testOfferAbove110Percent() {

        Property__c property = TestDataFactory.createProperty();
        Buyer__c buyer = TestDataFactory.createBuyer();

        Offer__c offer = new Offer__c(
            Property__c = property.Id,
            Buyer__c = buyer.Id,
            Offer_Amount__c = 110001,
            Expiry_Date__c = Date.today().addDays(30),
            Status__c = 'Submitted'
        );

        Test.startTest();
        Database.SaveResult result = Database.insert(offer, false);
        Test.stopTest();

        System.assertEquals(
            false,
            result.isSuccess(),
            'An offer above 110% should be rejected.'
        );

        System.assert(
            result.getErrors()[0].getMessage().contains(
                'Offer cannot exceed 110%'
            ),
            'Expected the 110% validation error.'
        );
    }

    // Test 4: Bulk insert of 200 valid offers
    @IsTest
    static void testBulkInsert200Offers() {

        Property__c property = TestDataFactory.createProperty();
        Buyer__c buyer = TestDataFactory.createBuyer();

        List<Offer__c> offers = new List<Offer__c>();

        for (Integer i = 0; i < 200; i++) {
            offers.add(new Offer__c(
                Property__c = property.Id,
                Buyer__c = buyer.Id,
                Offer_Amount__c = 100000,
                Expiry_Date__c = Date.today().addDays(30),
                Status__c = 'Submitted'
            ));
        }

        Test.startTest();
        List<Database.SaveResult> results = Database.insert(offers, false);
        Test.stopTest();

        System.assertEquals(
            200,
            results.size(),
            'All 200 offers should be processed.'
        );

        Integer successCount = 0;
        for (Database.SaveResult result : results) {
            if (result.isSuccess()) {
                successCount++;
            }
        }

        System.assertEquals(
            200,
            successCount,
            'All 200 valid offers should be inserted.'
        );
    }

    // Test 5: Handler edge cases (covers the early-exit lines)
    @IsTest
    static void testHandlerEdgeCases() {

        // 1. No Property: hits the early return
        Offer__c noProperty = new Offer__c(Offer_Amount__c = 5000);
        OfferTriggerHandler.beforeInsert(new List<Offer__c>{ noProperty });
        System.assertEquals(
            false,
            noProperty.hasErrors(),
            'No property: no error expected.'
        );

        // 2. Property but no amount: hits the continue on null amount
        Property__c property = TestDataFactory.createProperty();
        Offer__c noAmount = new Offer__c(Property__c = property.Id);
        OfferTriggerHandler.beforeInsert(new List<Offer__c>{ noAmount });
        System.assertEquals(
            false,
            noAmount.hasErrors(),
            'No amount: no error expected.'
        );

        // 3. Property no longer exists: hits the continue on a missing property
        Property__c gone = TestDataFactory.createProperty();
        Id goneId = gone.Id;
        delete gone;
        Offer__c orphan = new Offer__c(
            Property__c = goneId,
            Offer_Amount__c = 5000
        );
        OfferTriggerHandler.beforeInsert(new List<Offer__c>{ orphan });
        System.assertEquals(
            false,
            orphan.hasErrors(),
            'Missing property: no error expected.'
        );
    }
}