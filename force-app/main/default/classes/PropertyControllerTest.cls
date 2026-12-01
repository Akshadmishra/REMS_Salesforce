@IsTest
private class PropertyControllerTest {

    private static Set<Id> idsOf(List<Property__c> props) {
        Set<Id> ids = new Set<Id>();
        for (Property__c p : props) {
            ids.add(p.Id);
        }
        return ids;
    }

    @IsTest
    static void testSearchFilters() {
        Property__c wakadVilla = TestDataFactory.createProperty();
        wakadVilla.Territory__c = 'wakad';
        wakadVilla.Type__c = 'Villa';
        wakadVilla.Price__c = 15000000;
        wakadVilla.Status__c = 'Available';
        update wakadVilla;

        Property__c kothrudFlat = TestDataFactory.createProperty();
        kothrudFlat.Territory__c = 'kothrud';
        kothrudFlat.Type__c = 'Apartment';
        kothrudFlat.Price__c = 6000000;
        kothrudFlat.Status__c = 'Available';
        update kothrudFlat;

        Set<Id> all = idsOf(PropertyController.searchProperties(null, null, null, null));
        System.assert(all.contains(wakadVilla.Id) && all.contains(kothrudFlat.Id));

        Set<Id> byTerritory = idsOf(PropertyController.searchProperties('wakad', null, null, null));
        System.assert(byTerritory.contains(wakadVilla.Id));
        System.assert(!byTerritory.contains(kothrudFlat.Id));

        Set<Id> byType = idsOf(PropertyController.searchProperties(null, 'Apartment', null, null));
        System.assert(byType.contains(kothrudFlat.Id));
        System.assert(!byType.contains(wakadVilla.Id));

        Set<Id> byMin = idsOf(PropertyController.searchProperties(null, null, 10000000, null));
        System.assert(byMin.contains(wakadVilla.Id));
        System.assert(!byMin.contains(kothrudFlat.Id));

        Set<Id> byMax = idsOf(PropertyController.searchProperties(null, null, null, 10000000));
        System.assert(byMax.contains(kothrudFlat.Id));
        System.assert(!byMax.contains(wakadVilla.Id));

        System.assert(idsOf(PropertyController.searchProperties('wakad', 'Apartment', null, null)).isEmpty());
    }

    @IsTest
    static void testBookVisitSuccessAndBuyerReuse() {
        Property__c p = TestDataFactory.createProperty();
        p.Status__c = 'Available';
        update p;

        Id v1 = PropertyController.bookVisit(p.Id, 'Asha Rao', 'Asha@Example.com', Date.today().addDays(3));
        Id v2 = PropertyController.bookVisit(p.Id, 'Asha Rao', 'asha@example.com', Date.today().addDays(4));

        System.assertNotEquals(null, v1);
        System.assertNotEquals(v1, v2);
        System.assertEquals(1, [SELECT COUNT() FROM Buyer__c WHERE Email__c = 'asha@example.com']);
        System.assertEquals(2, [SELECT COUNT() FROM Visit__c WHERE Property__c = :p.Id]);
    }

    @IsTest
    static void testBookVisitPastDate() {
        Property__c p = TestDataFactory.createProperty();
        assertBookingFails(p.Id, 'Asha', 'a@example.com', Date.today().addDays(-1), 'past');
    }

    @IsTest
    static void testBookVisitMissingFields() {
        Property__c p = TestDataFactory.createProperty();
        assertBookingFails(p.Id, '', 'a@example.com', Date.today().addDays(1), 'required');
        assertBookingFails(p.Id, 'Asha', '', Date.today().addDays(1), 'required');
        assertBookingFails(p.Id, 'Asha', 'a@example.com', null, 'required');
        assertBookingFails(null, 'Asha', 'a@example.com', Date.today().addDays(1), 'required');
    }

    @IsTest
    static void testBookVisitSoldProperty() {
        Property__c p = TestDataFactory.createProperty();
        p.Status__c = 'Sold';
        update p;
        assertBookingFails(p.Id, 'Asha', 'a@example.com', Date.today().addDays(1), 'sold');
    }

    @IsTest
    static void testBookVisitPropertyNotFound() {
        Property__c p = TestDataFactory.createProperty();
        Id deletedId = p.Id;
        delete p;
        assertBookingFails(deletedId, 'Asha', 'a@example.com', Date.today().addDays(1), 'could not be found');
    }

    private static void assertBookingFails(Id propId, String n, String e, Date d, String expectedText) {
        Boolean failed = false;
        try {
            PropertyController.bookVisit(propId, n, e, d);
        } catch (AuraHandledException ex) {
            failed = true;
            System.assert(ex.getMessage().toLowerCase().contains(expectedText), 'Unexpected message: ' + ex.getMessage());
        }
        System.assert(failed, 'Expected the booking to fail.');
    }
}