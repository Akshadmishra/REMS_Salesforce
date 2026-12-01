trigger DealTrigger on Deal__c (before insert, before update, after insert, after update) {
    if (Trigger.isBefore) {
        DealTriggerHandler.calculateCommission(Trigger.new, Trigger.oldMap);
    }
    if (Trigger.isAfter) {
        DealTriggerHandler.markPropertiesSold(Trigger.new, Trigger.oldMap);
    }
}