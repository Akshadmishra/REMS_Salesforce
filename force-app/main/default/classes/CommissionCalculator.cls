public without sharing class CommissionCalculator {

    public static final Decimal JUNIOR_RATE = 0.01;
    public static final Decimal SENIOR_RATE = 0.015;
    public static final Decimal TOP_RATE    = 0.02;

    // Maximum commission per deal (placeholder; set your business cap and document it)
    public static final Decimal MAX_COMMISSION = 50000;

    public static Decimal getRate(String tier) {
        if (String.isBlank(tier)) {
            return 0;
        }
        switch on tier.trim().toLowerCase() {
            when 'junior' { return JUNIOR_RATE; }
            when 'senior' { return SENIOR_RATE; }
            when 'top'    { return TOP_RATE; }
            when else     { return 0; }
        }
    }

    public static Decimal calculate(Decimal dealValue, String tier) {
        if (dealValue == null || dealValue <= 0) {
            return 0;
        }
        Decimal commission = (dealValue * getRate(tier)).setScale(2, RoundingMode.HALF_UP);
        return commission > MAX_COMMISSION ? MAX_COMMISSION : commission;
    }

    public static void applyToDeals(List<Deal__c> deals) {
        if (deals == null || deals.isEmpty()) {
            return;
        }

        Set<Id> propertyIds = new Set<Id>();
        for (Deal__c d : deals) {
            if (d.Property__c != null) {
                propertyIds.add(d.Property__c);
            }
        }

        Map<Id, Id> agentUserByProperty = new Map<Id, Id>();
        Set<Id> userIds = new Set<Id>();
        for (Property__c p : [
            SELECT Id, Agent__c FROM Property__c WHERE Id IN :propertyIds
        ]) {
            if (p.Agent__c != null) {
                agentUserByProperty.put(p.Id, p.Agent__c);
                userIds.add(p.Agent__c);
            }
        }

        Map<Id, String> tierByUser = new Map<Id, String>();
        for (Agent__c a : [
            SELECT User__c, Tier__c FROM Agent__c WHERE User__c IN :userIds
        ]) {
            tierByUser.put(a.User__c, a.Tier__c);
        }

        for (Deal__c d : deals) {
            Id userId = agentUserByProperty.get(d.Property__c);
            String tier = (userId == null) ? null : tierByUser.get(userId);
            d.Commission__c = calculate(d.Sale_Price__c, tier);
        }
    }
}