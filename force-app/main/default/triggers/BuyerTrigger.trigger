trigger BuyerTrigger on Buyer__c (before insert) {
    BuyerTriggerHandler.beforeInsert(Trigger.new);
}