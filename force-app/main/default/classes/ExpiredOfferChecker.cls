public class ExpiredOfferChecker implements Schedulable {

    public void execute(SchedulableContext sc) {

        List<Offer__c> expiredOffers = [
            SELECT Id, Status__c, Expiry_Date__c
            FROM Offer__c
            WHERE Expiry_Date__c < TODAY
            AND Status__c = 'Submitted'
        ];

        for (Offer__c offer : expiredOffers) {
            offer.Status__c = 'Expired';
        }

        if (!expiredOffers.isEmpty()) {
            update expiredOffers;
        }
    }
}