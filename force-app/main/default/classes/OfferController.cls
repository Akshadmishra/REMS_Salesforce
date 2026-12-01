public with sharing class OfferController {

    @AuraEnabled(cacheable=true)
    public static List<Offer__c> getOffers(Id propertyId) {
        return [
            SELECT Id, Name, Offer_Amount__c, Status__c, Expiry_Date__c, Buyer__r.Name
            FROM Offer__c
            WHERE Property__c = :propertyId
            WITH USER_MODE
            ORDER BY Offer_Amount__c DESC
        ];
    }

    @AuraEnabled
    public static void updateOfferStatus(Id offerId, String newStatus) {
        if (newStatus != 'Accepted' && newStatus != 'Rejected') {
            throw newError('Status must be Accepted or Rejected.');
        }

        Offer__c offer = [
            SELECT Id, Status__c
            FROM Offer__c
            WHERE Id = :offerId
            WITH USER_MODE
            LIMIT 1
        ];
        if (offer.Status__c != 'Submitted') {
            throw newError('Only submitted offers can be accepted or rejected.');
        }

        offer.Status__c = newStatus;
        try {
            update as user offer;
        } catch (DmlException e) {
            throw newError(e.getDmlMessage(0));
        }
    }

    private static AuraHandledException newError(String msg) {
        AuraHandledException ex = new AuraHandledException(msg);
        ex.setMessage(msg);
        return ex;
    }
}