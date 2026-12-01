public without sharing class BuyerTriggerHandler {

    public static void beforeInsert(List<Buyer__c> newBuyers) {
        PropertyAssignmentService.assignAgents(newBuyers);
    }
}