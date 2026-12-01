public with sharing class DealService {

    public class DealServiceException extends Exception {}

    public static void closeDeal(Id dealId) {
        closeDeals(new List<Id>{ dealId });
    }

    public static void closeDeals(List<Id> dealIds) {
        List<Deal__c> deals = [
            SELECT Id, Name, OwnerId, Property__c, Offer__c,
                   Sale_Price__c, Commission__c, Close_Date__c
            FROM Deal__c
            WHERE Id IN :dealIds
        ];
        if (deals.isEmpty()) {
            throw new DealServiceException('No deals found.');
        }

        Set<Id> propertyIds = new Set<Id>();
        Set<Id> offerIds = new Set<Id>();
        for (Deal__c d : deals) {
            if (d.Property__c == null) {
                throw new DealServiceException('Deal ' + d.Name + ' has no Property.');
            }
            propertyIds.add(d.Property__c);
            if (d.Offer__c != null) {
                offerIds.add(d.Offer__c);
            }
        }

        Map<Id, Property__c> properties = new Map<Id, Property__c>([
            SELECT Id, Name, Status__c, Agent__c
            FROM Property__c
            WHERE Id IN :propertyIds
        ]);
        Map<Id, Offer__c> offers = new Map<Id, Offer__c>([
            SELECT Id, Offer_Amount__c
            FROM Offer__c
            WHERE Id IN :offerIds
        ]);

        // Find the Agent record for each property's agent (User)
        Set<Id> agentUserIds = new Set<Id>();
        for (Property__c p : properties.values()) {
            if (p.Agent__c != null) {
                agentUserIds.add(p.Agent__c);
            }
        }
        Map<Id, Agent__c> agentByUser = new Map<Id, Agent__c>();
        for (Agent__c a : [
            SELECT Id, User__c, Commission_Rate__c
            FROM Agent__c
            WHERE User__c IN :agentUserIds
        ]) {
            agentByUser.put(a.User__c, a);
        }

        // Close each deal
        for (Deal__c d : deals) {
            Property__c p = properties.get(d.Property__c);

            if (p.Status__c == 'Sold') {
                throw new DealServiceException(
                    'Property ' + p.Name + ' is already Sold (deal ' + d.Name + ').'
                );
            }

            // Sale price: keep it if set, otherwise take it from the Offer
            if (d.Sale_Price__c == null && d.Offer__c != null && offers.containsKey(d.Offer__c)) {
                d.Sale_Price__c = offers.get(d.Offer__c).Offer_Amount__c;
            }
            if (d.Sale_Price__c == null) {
                throw new DealServiceException(
                    'Deal ' + d.Name + ' has no Sale Price and no Offer amount to use.'
                );
            }

            if (d.Close_Date__c == null) {
                d.Close_Date__c = Date.today();
            }

            // Commission calculation
            d.Commission__c = calculateCommission(d.Sale_Price__c, agentByUser.get(p.Agent__c));

            // Property to Sold
            p.Status__c = 'Sold';
        }

        update deals;
        update properties.values();

        sendNotifications(deals, properties);
    }

    // Commission = Sale Price x Commission Rate / 100 (Percent fields store 2 for 2%)
    @TestVisible
    private static Decimal calculateCommission(Decimal salePrice, Agent__c agent) {
        if (salePrice == null || agent == null || agent.Commission_Rate__c == null) {
            return null;
        }
        return (salePrice * agent.Commission_Rate__c / 100).setScale(2);
    }

    private static void sendNotifications(List<Deal__c> deals, Map<Id, Property__c> properties) {
        List<Messaging.SingleEmailMessage> emails = new List<Messaging.SingleEmailMessage>();

        for (Deal__c d : deals) {
            Property__c p = properties.get(d.Property__c);

            Set<Id> recipients = new Set<Id>();
            recipients.add(d.OwnerId);
            if (p.Agent__c != null) {
                recipients.add(p.Agent__c);
            }

            for (Id userId : recipients) {
                // Only User Ids (005...) can be email targets, not queues
                if (!String.valueOf(userId).startsWith('005')) {
                    continue;
                }
                Messaging.SingleEmailMessage mail = new Messaging.SingleEmailMessage();
                mail.setTargetObjectId(userId);
                mail.setSaveAsActivity(false);
                mail.setSubject('Deal closed: ' + d.Name);
                mail.setPlainTextBody(
                    'The deal ' + d.Name + ' has been closed.\n\n'
                    + 'Property: ' + p.Name + ' (now Sold)\n'
                    + 'Sale price: ' + d.Sale_Price__c + '\n'
                    + 'Commission: ' + (d.Commission__c == null ? 'not calculated' : String.valueOf(d.Commission__c)) + '\n'
                    + 'Close date: ' + String.valueOf(d.Close_Date__c)
                );
                emails.add(mail);
            }
        }

        if (!emails.isEmpty()) {
            Messaging.sendEmail(emails, false);
        }
    }
}