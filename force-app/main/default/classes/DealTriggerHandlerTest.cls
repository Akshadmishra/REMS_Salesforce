@IsTest
private class DealTriggerHandlerTest {

    // Helper: agent + property + buyer + offer ready for a deal
    private static Offer__c setupOffer() {
        User me = [SELECT Id FROM User WHERE Id = :UserInfo.getUserId()];
        TestDataFactory.createAgent(me, 'Senior'); // use a Tier__c value from your picklist

        Property__c property = TestDataFactory.createProperty();
        Buyer__c buyer = TestDataFactory.createBuyer();
        return TestDataFactory.createOffer(property.Id, buyer.Id, 100000);
    }

    // Test 1: Deal inserted WITH Close_Date__c marks the property Sold
    @IsTest
    static void testInsertWithCloseDateMarksPropertySold() {
        Offer__c offer = setupOffer();

        Test.startTest();
        Deal__c deal = TestDataFactory.createDeal(offer.Property__c, offer.Id, 100000);
        Test.stopTest();

        Property__c p = [SELECT Status__c FROM Property__c WHERE Id = :offer.Property__c];
        System.assertEquals('Sold', p.Status__c, 'Property should be Sold after a closed deal.');
        System.assertNotEquals(null, deal.Id);
    }

    // Test 2: Changing an existing close date does NOT re-mark the property
    @IsTest
    static void testCloseDateChangeDoesNotReSellProperty() {
        Offer__c offer = setupOffer();
        Deal__c deal = TestDataFactory.createDeal(offer.Property__c, offer.Id, 100000);

        // Trigger already set the property to Sold; put it back
        Property__c p = [SELECT Id, Status__c FROM Property__c WHERE Id = :offer.Property__c];
        p.Status__c = 'Available';
        update p;

        Test.startTest();
        deal.Close_Date__c = Date.today().addDays(1);
        update deal;
        Test.stopTest();

        Property__c after = [SELECT Status__c FROM Property__c WHERE Id = :offer.Property__c];
        System.assertEquals('Available', after.Status__c,
            'Close date was already set, so the property should not be re-marked Sold.');
    }

    // Test 3: Changing Sale_Price__c recalculates commission
    @IsTest
    static void testSalePriceChangeRecalculatesCommission() {
        Offer__c offer = setupOffer();
        Deal__c deal = TestDataFactory.createDeal(offer.Property__c, offer.Id, 100000);

        Decimal originalCommission = [SELECT Commission__c FROM Deal__c WHERE Id = :deal.Id].Commission__c;

        Test.startTest();
        deal.Sale_Price__c = 200000;
        update deal;
        Test.stopTest();

        Decimal newCommission = [SELECT Commission__c FROM Deal__c WHERE Id = :deal.Id].Commission__c;
        System.assertNotEquals(0, newCommission, 'Commission should be calculated.');
        System.assertNotEquals(originalCommission, newCommission, 'Commission should change when price changes.');
    }

    // Test 4: Updating an unrelated field does NOT recalculate (covers the skip branch)
    @IsTest
    static void testUnrelatedUpdateSkipsRecalculation() {
        Offer__c offer = setupOffer();
        Deal__c deal = TestDataFactory.createDeal(offer.Property__c, offer.Id, 100000);

        Decimal before = [SELECT Commission__c FROM Deal__c WHERE Id = :deal.Id].Commission__c;

        Test.startTest();
        deal.Name = 'Renamed Deal';
        update deal;
        Test.stopTest();

        Decimal after = [SELECT Commission__c FROM Deal__c WHERE Id = :deal.Id].Commission__c;
        System.assertEquals(before, after, 'Commission should be unchanged.');
    }

    // Test 5: Already-Sold property is skipped (covers the Status != 'Sold' filter)
    @IsTest
    static void testAlreadySoldPropertyNotUpdatedAgain() {
        Offer__c offer = setupOffer();
        Property__c p = [SELECT Id, Status__c FROM Property__c WHERE Id = :offer.Property__c];
        p.Status__c = 'Sold';
        update p;

        Test.startTest();
        Deal__c deal = TestDataFactory.createDeal(offer.Property__c, offer.Id, 100000);
        Test.stopTest();

        Property__c after = [SELECT Status__c FROM Property__c WHERE Id = :offer.Property__c];
        System.assertEquals('Sold', after.Status__c);
        System.assertNotEquals(null, deal.Id);
    }

    // Test 6: Bulk, 200 deals each with its own property and offer
    @IsTest
    static void testBulkInsert200Deals() {
        User me = [SELECT Id FROM User WHERE Id = :UserInfo.getUserId()];
        TestDataFactory.createAgent(me, 'Senior');
        Buyer__c buyer = TestDataFactory.createBuyer();

        List<Property__c> properties = new List<Property__c>();
        for (Integer i = 0; i < 200; i++) {
            properties.add(new Property__c(
                Name = 'Bulk Property ' + i,
                Price__c = 100000,
                Area__c = 1200,
                Estimated_Value__c = 95000,
                Type__c = 'Apartment',
                Status__c = 'Available',
                Territory__c = 'kothrud',
                Agent__c = UserInfo.getUserId()
            ));
        }
        insert properties;

        List<Offer__c> offers = new List<Offer__c>();
        for (Property__c p : properties) {
            offers.add(new Offer__c(
                Property__c = p.Id,
                Buyer__c = buyer.Id,
                Offer_Amount__c = 100000,
                Expiry_Date__c = Date.today().addDays(30),
                Status__c = 'Submitted'
            ));
        }
        insert offers;

        List<Deal__c> deals = new List<Deal__c>();
        for (Integer i = 0; i < 200; i++) {
            deals.add(new Deal__c(
                Name = 'Bulk Deal ' + i,
                Property__c = properties[i].Id,
                Offer__c = offers[i].Id,
                Sale_Price__c = 100000,
                Close_Date__c = Date.today()
            ));
        }

        Test.startTest();
        insert deals;
        Test.stopTest();

        Integer soldCount = [SELECT COUNT() FROM Property__c WHERE Status__c = 'Sold'];
        System.assertEquals(200, soldCount, 'All 200 properties should be Sold.');
    }
}