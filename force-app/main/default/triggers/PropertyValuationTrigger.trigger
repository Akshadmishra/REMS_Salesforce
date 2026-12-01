trigger PropertyValuationTrigger on Property__c (after insert) {
    Integer remaining = Limits.getLimitFutureCalls() - Limits.getFutureCalls();
    for (Property__c p : Trigger.new) {
        if (p.Estimated_Value__c == null && remaining > 0
            && !System.isFuture() && !System.isBatch()) {
            PropertyValuationCallout.fetchAndUpdateAsync(p.Id);
            remaining--;
        }
    }
}