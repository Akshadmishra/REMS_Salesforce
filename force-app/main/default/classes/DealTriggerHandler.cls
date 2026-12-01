public without sharing class DealTriggerHandler {

    // BEFORE insert/update: set Commission__c using CommissionCalculator.
    // Runs on insert, or on update only when Sale_Price__c or Property__c changed.
    public static void calculateCommission(List<Deal__c> newDeals, Map<Id, Deal__c> oldMap) {
        List<Deal__c> toCalculate = new List<Deal__c>();
        for (Deal__c d : newDeals) {
            if (oldMap == null) {
                toCalculate.add(d);
            } else {
                Deal__c old = oldMap.get(d.Id);
                if (d.Sale_Price__c != old.Sale_Price__c || d.Property__c != old.Property__c) {
                    toCalculate.add(d);
                }
            }
        }
        CommissionCalculator.applyToDeals(toCalculate);
    }

    // AFTER insert/update: when Close_Date__c is first filled in, set the Property to Sold.
    public static void markPropertiesSold(List<Deal__c> newDeals, Map<Id, Deal__c> oldMap) {
        Set<Id> propertyIds = new Set<Id>();
        for (Deal__c d : newDeals) {
            if (d.Close_Date__c == null || d.Property__c == null) {
                continue;
            }
            Boolean justClosed = (oldMap == null) || (oldMap.get(d.Id).Close_Date__c == null);
            if (justClosed) {
                propertyIds.add(d.Property__c);
            }
        }
        if (propertyIds.isEmpty()) {
            return;
        }

        List<Property__c> toUpdate = new List<Property__c>();
        for (Property__c p : [
            SELECT Id, Status__c FROM Property__c
            WHERE Id IN :propertyIds AND Status__c != 'Sold'
        ]) {
            p.Status__c = 'Sold';
            toUpdate.add(p);
        }
        if (!toUpdate.isEmpty()) {
            // Run in system mode so agents without Edit on Property can still close a deal
            update as system toUpdate;
        }
    }
}