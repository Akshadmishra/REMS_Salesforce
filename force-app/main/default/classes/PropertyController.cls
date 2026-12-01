public with sharing class PropertyController {

    @AuraEnabled(cacheable=true)
    public static List<Property__c> searchProperties(
        String territory,
        String propertyType,
        Decimal minPrice,
        Decimal maxPrice
    ) {
        List<String> conditions = new List<String>();

        if (String.isNotBlank(territory)) {
            conditions.add('Territory__c = :territory');
        }
        if (String.isNotBlank(propertyType)) {
            conditions.add('Type__c = :propertyType');
        }
        if (minPrice != null) {
            conditions.add('Price__c >= :minPrice');
        }
        if (maxPrice != null) {
            conditions.add('Price__c <= :maxPrice');
        }

        String soql = 'SELECT Id, Name, Price__c, Area__c, Status__c, Type__c, Territory__c, Image_URL__c FROM Property__c';
        if (!conditions.isEmpty()) {
            soql += ' WHERE ' + String.join(conditions, ' AND ');
        }
        soql += ' WITH USER_MODE ORDER BY CreatedDate DESC LIMIT 50';

        return Database.query(soql);
    }

    @AuraEnabled
    public static Id bookVisit(Id propertyId, String buyerName, String buyerEmail, Date visitDate) {
        if (propertyId == null || String.isBlank(buyerName) || String.isBlank(buyerEmail) || visitDate == null) {
            throw newError('Name, email and visit date are required.');
        }
        if (visitDate < Date.today()) {
            throw newError('Visit date cannot be in the past.');
        }

        List<Property__c> props = [SELECT Id, Status__c FROM Property__c WHERE Id = :propertyId LIMIT 1];
        if (props.isEmpty()) {
            throw newError('This property could not be found.');
        }
        if (props[0].Status__c == 'Sold') {
            throw newError('This property has already been sold.');
        }

        try {
            return new BookingWriter().createVisit(
                propertyId,
                buyerName,
                buyerEmail.trim().toLowerCase(),
                visitDate
            );
        } catch (DmlException e) {
            throw newError(e.getDmlMessage(0));
        }
    }

    private static AuraHandledException newError(String msg) {
        AuraHandledException ex = new AuraHandledException(msg);
        ex.setMessage(msg);
        return ex;
    }

    // Runs without sharing: a guest visitor can only read properties, and a Visit
    // (master-detail child of Property) needs more access than that to be created.
    // Inputs are validated in bookVisit before this class is called.
    private without sharing class BookingWriter {
        public Id createVisit(Id propertyId, String name, String email, Date visitDate) {
            Id buyerId = findOrCreateBuyer(name, email);
            Visit__c visit = new Visit__c(
                Property__c = propertyId,
                Buyer__c = buyerId,
                Visit_Date__c = visitDate
            );
            insert visit;
            return visit.Id;
        }

        private Id findOrCreateBuyer(String name, String email) {
            List<Buyer__c> existing = [SELECT Id FROM Buyer__c WHERE Email__c = :email LIMIT 1];
            if (!existing.isEmpty()) {
                return existing[0].Id;
            }
            Buyer__c b = new Buyer__c(Name = name, Email__c = email);
            insert b;
            return b.Id;
        }
    }
}