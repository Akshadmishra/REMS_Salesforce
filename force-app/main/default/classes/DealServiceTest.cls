@IsTest
private class DealServiceTest {

    // Helper: agent + property + buyer + offer + deal, property reset to Available
    private static Deal__c setupOpenDeal() {
        User me = [SELECT Id FROM User WHERE Id = :UserInfo.getUserId()];
        TestDataFactory.createAgent(me, 'Senior');

        Property__c property = TestDataFactory.createProperty();
        Buyer__c buyer = TestDataFactory.createBuyer();
        Offer__c offer = TestDataFactory.createOffer(property.Id, buyer.Id, 100000);
        Deal__c deal = TestDataFactory.createDeal(property.Id, offer.Id, 100000);

        // DealTrigger already marked the property Sold on insert; reopen it
        property.Status__c = 'Available';
        update property;
        return deal;
    }

    // Test 1: Happy path: deal closed, property Sold, commission set, email sent
    @IsTest
    static void testCloseDealSuccess() {
        Deal__c deal = setupOpenDeal();

        Test.startTest();
        DealService.closeDeal(deal.Id);
        Integer emailCalls = Limits.getEmailInvocations();
        Test.stopTest();

        Deal__c after = [SELECT Commission__c, Close_Date__c, Property__c FROM Deal__c WHERE Id = :deal.Id];
        Property__c p = [SELECT Status__c FROM Property__c WHERE Id = :after.Property__c];

        System.assertEquals('Sold', p.Status__c, 'Property should be Sold.');
        System.assertNotEquals(null, after.Commission__c, 'Commission should be calculated.');
        System.assertNotEquals(null, after.Close_Date__c, 'Close date should be set.');
        System.assertEquals(1, emailCalls, 'One notification batch should be sent.');
    }

    // Test 2: No deals found
    @IsTest
    static void testNoDealsFound() {
        Deal__c deal = setupOpenDeal();
        Id deletedId = deal.Id;
        delete deal;

        Boolean thrown = false;
        try {
            DealService.closeDeal(deletedId);
        } catch (DealService.DealServiceException e) {
            thrown = true;
            System.assert(e.getMessage().contains('No deals found'));
        }
        System.assert(thrown, 'Expected DealServiceException.');
    }

    // Test 3: Property already Sold (the trigger marks it Sold on insert)
    @IsTest
    static void testPropertyAlreadySold() {
        User me = [SELECT Id FROM User WHERE Id = :UserInfo.getUserId()];
        TestDataFactory.createAgent(me, 'Senior');
        Property__c property = TestDataFactory.createProperty();
        Buyer__c buyer = TestDataFactory.createBuyer();
        Offer__c offer = TestDataFactory.createOffer(property.Id, buyer.Id, 100000);
        Deal__c deal = TestDataFactory.createDeal(property.Id, offer.Id, 100000);

        Boolean thrown = false;
        try {
            DealService.closeDeal(deal.Id);
        } catch (DealService.DealServiceException e) {
            thrown = true;
            System.assert(e.getMessage().contains('already Sold'));
        }
        System.assert(thrown, 'Expected already Sold exception.');
    }

    // Test 4: Deal with no Property (skipped if Property__c is required on Deal)
    @IsTest
    static void testDealWithoutProperty() {
        Deal__c deal = new Deal__c(Name = 'No Property', Sale_Price__c = 100000, Close_Date__c = Date.today());
        Database.SaveResult sr = Database.insert(deal, false);
        if (!sr.isSuccess()) {
            return; // Property__c is required, so this branch can't be reached
        }

        Boolean thrown = false;
        try {
            DealService.closeDeal(deal.Id);
        } catch (DealService.DealServiceException e) {
            thrown = true;
            System.assert(e.getMessage().contains('no Property'));
        }
        System.assert(thrown, 'Expected no Property exception.');
    }

    // Test 5: Sale price taken from the Offer when blank (skipped if Sale_Price__c is required)
    @IsTest
    static void testSalePriceTakenFromOffer() {
        User me = [SELECT Id FROM User WHERE Id = :UserInfo.getUserId()];
        TestDataFactory.createAgent(me, 'Senior');
        Property__c property = TestDataFactory.createProperty();
        Buyer__c buyer = TestDataFactory.createBuyer();
        Offer__c offer = TestDataFactory.createOffer(property.Id, buyer.Id, 90000);

        Deal__c deal = new Deal__c(
            Name = 'No Price', Property__c = property.Id, Offer__c = offer.Id,
            Close_Date__c = Date.today()
        );
        Database.SaveResult sr = Database.insert(deal, false);
        if (!sr.isSuccess()) {
            return; // Sale_Price__c is required
        }
        property.Status__c = 'Available';
        update property;

        Test.startTest();
        DealService.closeDeal(deal.Id);
        Test.stopTest();

        Deal__c after = [SELECT Sale_Price__c FROM Deal__c WHERE Id = :deal.Id];
        System.assertEquals(90000, after.Sale_Price__c, 'Price should come from the offer.');
    }

    // Test 6: No Sale Price and no Offer (skipped if Sale_Price__c is required)
    @IsTest
    static void testNoSalePriceNoOffer() {
        Property__c property = TestDataFactory.createProperty();
        Deal__c deal = new Deal__c(Name = 'Nothing', Property__c = property.Id, Close_Date__c = Date.today());
        Database.SaveResult sr = Database.insert(deal, false);
        if (!sr.isSuccess()) {
            return;
        }
        property.Status__c = 'Available';
        update property;

        Boolean thrown = false;
        try {
            DealService.closeDeal(deal.Id);
        } catch (DealService.DealServiceException e) {
            thrown = true;
            System.assert(e.getMessage().contains('no Sale Price'));
        }
        System.assert(thrown, 'Expected no Sale Price exception.');
    }

    // Test 7: Property has no agent, so commission is not calculated
    @IsTest
    static void testPropertyWithoutAgent() {
        Property__c property = new Property__c(
            Name = 'No Agent Property', Price__c = 100000, Area__c = 1200,
            Estimated_Value__c = 95000, Type__c = 'Apartment',
            Status__c = 'Available', Territory__c = 'kothrud'
        );
        insert property;
        Buyer__c buyer = TestDataFactory.createBuyer();
        Offer__c offer = TestDataFactory.createOffer(property.Id, buyer.Id, 100000);
        Deal__c deal = TestDataFactory.createDeal(property.Id, offer.Id, 100000);
        property.Status__c = 'Available';
        update property;

        Test.startTest();
        DealService.closeDeal(deal.Id);
        Test.stopTest();

        Property__c p = [SELECT Status__c FROM Property__c WHERE Id = :property.Id];
        System.assertEquals('Sold', p.Status__c);
    }

    // Test 8: calculateCommission directly (@TestVisible)
    @IsTest
    static void testCalculateCommission() {
        Agent__c agent = new Agent__c(Commission_Rate__c = 2);
        System.assertEquals(2000.00, DealService.calculateCommission(100000, agent));
        System.assertEquals(null, DealService.calculateCommission(null, agent));
        System.assertEquals(null, DealService.calculateCommission(100000, null));
        System.assertEquals(null, DealService.calculateCommission(100000, new Agent__c()));
    }

    // Test 9: Bulk, close 200 deals at once
    @IsTest
    static void testBulkCloseDeals() {
        User me = [SELECT Id FROM User WHERE Id = :UserInfo.getUserId()];
        TestDataFactory.createAgent(me, 'Senior');
        Buyer__c buyer = TestDataFactory.createBuyer();

        List<Property__c> properties = new List<Property__c>();
        for (Integer i = 0; i < 200; i++) {
            properties.add(new Property__c(
                Name = 'Bulk Property ' + i, Price__c = 100000, Area__c = 1200,
                Estimated_Value__c = 95000, Type__c = 'Apartment',
                Status__c = 'Available', Territory__c = 'kothrud',
                Agent__c = UserInfo.getUserId()
            ));
        }
        insert properties;

        List<Offer__c> offers = new List<Offer__c>();
        for (Property__c p : properties) {
            offers.add(new Offer__c(
                Property__c = p.Id, Buyer__c = buyer.Id, Offer_Amount__c = 100000,
                Expiry_Date__c = Date.today().addDays(30), Status__c = 'Submitted'
            ));
        }
        insert offers;

        List<Deal__c> deals = new List<Deal__c>();
        for (Integer i = 0; i < 200; i++) {
            deals.add(new Deal__c(
                Name = 'Bulk Deal ' + i, Property__c = properties[i].Id,
                Offer__c = offers[i].Id, Sale_Price__c = 100000,
                Close_Date__c = Date.today()
            ));
        }
        insert deals;

        // Triggers marked them Sold on insert; reopen them
        for (Property__c p : properties) {
            p.Status__c = 'Available';
        }
        update properties;

        List<Id> dealIds = new List<Id>();
        for (Deal__c d : deals) {
            dealIds.add(d.Id);
        }

        Test.startTest();
        DealService.closeDeals(dealIds);
        Test.stopTest();

        System.assertEquals(200, [SELECT COUNT() FROM Property__c WHERE Status__c = 'Sold']);
    }
}