@IsTest
private class OfferControllerTest {

    private static Property__c makeProperty() {
        Property__c p = TestDataFactory.createProperty();
        p.Price__c = 6500000;
        p.Status__c = 'Available';
        update p;
        return p;
    }

    private static Buyer__c makeBuyer(String name, String email) {
        Buyer__c b = new Buyer__c(Name = name, Email__c = email);
        insert b;
        return b;
    }

    private static Offer__c makeOffer(Id propertyId, Id buyerId, Decimal amount) {
        Offer__c o = new Offer__c(
            Property__c = propertyId,
            Buyer__c = buyerId,
            Offer_Amount__c = amount,
            Expiry_Date__c = Date.today().addDays(30),
            Status__c = 'Submitted'
        );
        insert o;
        return o;
    }

    @IsTest
    static void testGetOffersSortedByAmount() {
        Property__c p = makeProperty();
        Buyer__c b1 = makeBuyer('Asha Rao', 'asha@example.com');
        Buyer__c b2 = makeBuyer('Meera Joshi', 'meera@example.com');
        makeOffer(p.Id, b1.Id, 6300000);
        makeOffer(p.Id, b2.Id, 6450000);

        List<Offer__c> offers = OfferController.getOffers(p.Id);
        System.assertEquals(2, offers.size());
        System.assertEquals(6450000, offers[0].Offer_Amount__c, 'Highest offer first.');
        System.assertEquals('Meera Joshi', offers[0].Buyer__r.Name);
    }

    @IsTest
    static void testGetOffersEmptyForOtherProperty() {
        Property__c p = makeProperty();
        System.assertEquals(0, OfferController.getOffers(p.Id).size());
    }

    @IsTest
    static void testAcceptOffer() {
        Property__c p = makeProperty();
        Offer__c o = makeOffer(p.Id, makeBuyer('Asha Rao', 'asha@example.com').Id, 6300000);

        Test.startTest();
        OfferController.updateOfferStatus(o.Id, 'Accepted');
        Test.stopTest();

        System.assertEquals('Accepted', [SELECT Status__c FROM Offer__c WHERE Id = :o.Id].Status__c);
    }

    @IsTest
    static void testRejectOffer() {
        Property__c p = makeProperty();
        Offer__c o = makeOffer(p.Id, makeBuyer('Asha Rao', 'asha@example.com').Id, 6300000);

        OfferController.updateOfferStatus(o.Id, 'Rejected');

        System.assertEquals('Rejected', [SELECT Status__c FROM Offer__c WHERE Id = :o.Id].Status__c);
    }

    @IsTest
    static void testInvalidStatusRejected() {
        Property__c p = makeProperty();
        Offer__c o = makeOffer(p.Id, makeBuyer('Asha Rao', 'asha@example.com').Id, 6300000);

        Boolean failed = false;
        try {
            OfferController.updateOfferStatus(o.Id, 'Expired');
        } catch (AuraHandledException e) {
            failed = true;
            System.assert(e.getMessage().contains('Accepted or Rejected'));
        }
        System.assert(failed, 'Expected an error for an invalid status.');
    }

    @IsTest
    static void testOnlySubmittedOffersCanChange() {
        Property__c p = makeProperty();
        Offer__c o = makeOffer(p.Id, makeBuyer('Asha Rao', 'asha@example.com').Id, 6300000);
        OfferController.updateOfferStatus(o.Id, 'Rejected');

        Boolean failed = false;
        try {
            OfferController.updateOfferStatus(o.Id, 'Accepted');
        } catch (AuraHandledException e) {
            failed = true;
            System.assert(e.getMessage().contains('Only submitted'));
        }
        System.assert(failed, 'Expected an error for a non-submitted offer.');
    }
}