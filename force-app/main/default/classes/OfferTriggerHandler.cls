// Offer validation: offers above 110% of asking price are rejected
public without sharing class OfferTriggerHandler {

    public static void beforeInsert(List<Offer__c> newOffers) {
        validateOfferAmount(newOffers);
    }

    public static void afterUpdate(List<Offer__c> newOffers, Map<Id, Offer__c> oldMap) {
        Set<Id> acceptedOfferIds = new Set<Id>();
        Set<Id> acceptedPropertyIds = new Set<Id>();
        Set<Id> rejectedPropertyIds = new Set<Id>();

        for (Offer__c o : newOffers) {
            Offer__c old = oldMap.get(o.Id);
            if (o.Property__c == null || o.Status__c == old.Status__c) {
                continue;
            }
            if (o.Status__c == 'Accepted') {
                acceptedOfferIds.add(o.Id);
                acceptedPropertyIds.add(o.Property__c);
            } else if (o.Status__c == 'Rejected') {
                rejectedPropertyIds.add(o.Property__c);
            }
        }

        if (!acceptedPropertyIds.isEmpty()) {
            handleAcceptance(acceptedOfferIds, acceptedPropertyIds);
        }
        if (!rejectedPropertyIds.isEmpty()) {
            handleRejection(rejectedPropertyIds);
        }
    }

    // Accepted: property -> under offer, other open offers -> closed
    private static void handleAcceptance(Set<Id> acceptedOfferIds, Set<Id> propertyIds) {
        List<Property__c> properties = new List<Property__c>();
        for (Property__c p : [
            SELECT Id FROM Property__c
            WHERE Id IN :propertyIds AND Status__c = 'Available'
        ]) {
            p.Status__c = 'under offer';
            properties.add(p);
        }
        if (!properties.isEmpty()) {
            update properties;
        }

        List<Offer__c> others = new List<Offer__c>();
        for (Offer__c o : [
            SELECT Id FROM Offer__c
            WHERE Property__c IN :propertyIds
              AND Id NOT IN :acceptedOfferIds
              AND Status__c = 'Submitted'
        ]) {
            o.Status__c = 'closed';
            others.add(o);
        }
        if (!others.isEmpty()) {
            update others;
        }
    }

    // Rejected: if no Accepted offer remains, an 'under offer' property becomes Available again
    private static void handleRejection(Set<Id> propertyIds) {
        Set<Id> stillAccepted = new Set<Id>();
        for (AggregateResult ar : [
            SELECT Property__c prop FROM Offer__c
            WHERE Property__c IN :propertyIds AND Status__c = 'Accepted'
            GROUP BY Property__c
        ]) {
            stillAccepted.add((Id) ar.get('prop'));
        }

        List<Property__c> toReopen = new List<Property__c>();
        for (Property__c p : [
            SELECT Id FROM Property__c
            WHERE Id IN :propertyIds AND Status__c = 'under offer'
        ]) {
            if (!stillAccepted.contains(p.Id)) {
                p.Status__c = 'Available';
                toReopen.add(p);
            }
        }
        if (!toReopen.isEmpty()) {
            update toReopen;
        }
    }

    private static void validateOfferAmount(List<Offer__c> offers) {
        Set<Id> propertyIds = new Set<Id>();
        for (Offer__c o : offers) {
            if (o.Property__c != null) {
                propertyIds.add(o.Property__c);
            }
        }
        if (propertyIds.isEmpty()) {
            return;
        }

        Map<Id, Property__c> properties = new Map<Id, Property__c>(
            [SELECT Id, Price__c FROM Property__c WHERE Id IN :propertyIds]
        );

        for (Offer__c o : offers) {
            if (o.Property__c == null || o.Offer_Amount__c == null) {
                continue;
            }
            Property__c prop = properties.get(o.Property__c);
            if (prop == null || prop.Price__c == null) {
                continue;
            }
            Decimal maxAllowed = prop.Price__c * 1.10;
            if (o.Offer_Amount__c > maxAllowed) {
                o.Offer_Amount__c.addError(
                    'Offer cannot exceed 110% of the asking price. Maximum allowed: '
                    + maxAllowed.setScale(2)
                );
            }
        }
    }
}