@IsTest
private class OfferAfterUpdateTest {

    private static String propStatus(Id id) {
        return [SELECT Status__c FROM Property__c WHERE Id = :id].Status__c;
    }
    private static String offerStatus(Id id) {
        return [SELECT Status__c FROM Offer__c WHERE Id = :id].Status__c;
    }

    // Accepting an offer: property 'under offer', other open offers 'closed'
    @IsTest
    static void testAcceptanceUpdatesPropertyAndClosesOthers() {
        Property__c p = TestDataFactory.createProperty();
        Buyer__c b = TestDataFactory.createBuyer();
        Offer__c winner = TestDataFactory.createOffer(p.Id, b.Id, 100000);
        Offer__c loser1 = TestDataFactory.createOffer(p.Id, b.Id, 95000);
        Offer__c loser2 = TestDataFactory.createOffer(p.Id, b.Id, 90000);

        Test.startTest();
        winner.Status__c = 'Accepted';
        update winner;
        Test.stopTest();

        System.assertEquals('under offer', propStatus(p.Id));
        System.assertEquals('Accepted', offerStatus(winner.Id));
        System.assertEquals('closed', offerStatus(loser1.Id));
        System.assertEquals('closed', offerStatus(loser2.Id));
    }

    // Updating something other than status does nothing
    @IsTest
    static void testNonStatusUpdateIgnored() {
        Property__c p = TestDataFactory.createProperty();
        Offer__c o = TestDataFactory.createOffer(p.Id, TestDataFactory.createBuyer().Id, 100000);

        Test.startTest();
        o.Offer_Amount__c = 99000;
        update o;
        Test.stopTest();

        System.assertEquals('Available', propStatus(p.Id));
        System.assertEquals('Submitted', offerStatus(o.Id));
    }

    // A status change that needs no action (Expired) leaves the property alone
    @IsTest
    static void testOtherStatusChangeIgnored() {
        Property__c p = TestDataFactory.createProperty();
        Offer__c o = TestDataFactory.createOffer(p.Id, TestDataFactory.createBuyer().Id, 100000);

        Test.startTest();
        o.Status__c = 'Expired';
        update o;
        Test.stopTest();

        System.assertEquals('Available', propStatus(p.Id));
    }

    // Rejecting the accepted offer reopens the property
    @IsTest
    static void testRejectingAcceptedOfferReopensProperty() {
        Property__c p = TestDataFactory.createProperty();
        Offer__c o = TestDataFactory.createOffer(p.Id, TestDataFactory.createBuyer().Id, 100000);
        o.Status__c = 'Accepted';
        update o;
        System.assertEquals('under offer', propStatus(p.Id));

        Test.startTest();
        o.Status__c = 'Rejected';
        update o;
        Test.stopTest();

        System.assertEquals('Available', propStatus(p.Id));
    }

    // Rejecting a pending offer while another is accepted keeps the property 'under offer'
    @IsTest
    static void testRejectingOtherOfferKeepsUnderOffer() {
        Property__c p = TestDataFactory.createProperty();
        Buyer__c b = TestDataFactory.createBuyer();
        Offer__c winner = TestDataFactory.createOffer(p.Id, b.Id, 100000);
        Offer__c other = TestDataFactory.createOffer(p.Id, b.Id, 90000);
        winner.Status__c = 'Accepted';
        update winner;

        // 'other' was auto-closed; reopen it so it can be rejected
        other = [SELECT Id, Status__c FROM Offer__c WHERE Id = :other.Id];
        other.Status__c = 'Submitted';
        update other;

        Test.startTest();
        other.Status__c = 'Rejected';
        update other;
        Test.stopTest();

        System.assertEquals('under offer', propStatus(p.Id));
    }

    // A Sold property is never changed by acceptance
    @IsTest
    static void testSoldPropertyNotChanged() {
        Property__c p = TestDataFactory.createProperty();
        Offer__c o = TestDataFactory.createOffer(p.Id, TestDataFactory.createBuyer().Id, 100000);
        p.Status__c = 'Sold';
        update p;

        Test.startTest();
        o.Status__c = 'Accepted';
        update o;
        Test.stopTest();

        System.assertEquals('Sold', propStatus(p.Id));
    }

    // Bulk: 200 offers accepted at once, each on its own property
    @IsTest
    static void testBulkAcceptance200() {
        Buyer__c b = TestDataFactory.createBuyer();
        List<Property__c> props = new List<Property__c>();
        for (Integer i = 0; i < 200; i++) {
            props.add(new Property__c(
                Name = 'Bulk ' + i, Price__c = 100000, Area__c = 1200,
                Estimated_Value__c = 95000, Type__c = 'Apartment',
                Status__c = 'Available', Territory__c = 'kothrud',
                Agent__c = UserInfo.getUserId()
            ));
        }
        insert props;

        List<Offer__c> offers = new List<Offer__c>();
        for (Property__c p : props) {
            offers.add(new Offer__c(
                Property__c = p.Id, Buyer__c = b.Id, Offer_Amount__c = 100000,
                Expiry_Date__c = Date.today().addDays(30), Status__c = 'Submitted'
            ));
        }
        insert offers;

        for (Offer__c o : offers) {
            o.Status__c = 'Accepted';
        }
        Test.startTest();
        update offers;
        Test.stopTest();

        System.assertEquals(200, [SELECT COUNT() FROM Property__c WHERE Status__c = 'under offer']);
    }
}