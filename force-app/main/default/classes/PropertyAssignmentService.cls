public with sharing class PropertyAssignmentService {

    // Assigns agents to buyers that have no Assigned_Agent__c yet.
    // Match: Buyer.Preferred_Area__c = Agent.Territory__c (case-insensitive)
    // Load balancing: the agent with the fewest assigned buyers wins.
    public static void assignAgents(List<Buyer__c> buyers) {
        if (buyers == null || buyers.isEmpty()) {
            return;
        }

        // 1) Only buyers that still need an agent
        List<Buyer__c> toAssign = new List<Buyer__c>();
        for (Buyer__c b : buyers) {
            if (b.Assigned_Agent__c == null) {
                toAssign.add(b);
            }
        }
        if (toAssign.isEmpty()) {
            return;
        }

        // 2) Agents grouped by territory (one query)
        Map<String, List<Agent__c>> agentsByTerritory = new Map<String, List<Agent__c>>();
        Set<Id> userIds = new Set<Id>();
        for (Agent__c a : [
            SELECT Id, User__c, Territory__c
            FROM Agent__c
            WHERE User__c != null AND Territory__c != null
        ]) {
            String key = a.Territory__c.toLowerCase();
            if (!agentsByTerritory.containsKey(key)) {
                agentsByTerritory.put(key, new List<Agent__c>());
            }
            agentsByTerritory.get(key).add(a);
            userIds.add(a.User__c);
        }
        if (agentsByTerritory.isEmpty()) {
            return;
        }

        // 3) Current workload per agent user (one aggregate query)
        Map<Id, Integer> load = new Map<Id, Integer>();
        for (Id u : userIds) {
            load.put(u, 0);
        }
        for (AggregateResult ar : [
            SELECT Assigned_Agent__c agentUser, COUNT(Id) cnt
            FROM Buyer__c
            WHERE Assigned_Agent__c IN :userIds
            GROUP BY Assigned_Agent__c
        ]) {
            load.put((Id) ar.get('agentUser'), (Integer) ar.get('cnt'));
        }

        // 4) Give each buyer the least-loaded agent in their area
        for (Buyer__c b : toAssign) {
            if (String.isBlank(b.Preferred_Area__c)) {
                continue;
            }
            List<Agent__c> candidates = agentsByTerritory.get(b.Preferred_Area__c.toLowerCase());
            if (candidates == null || candidates.isEmpty()) {
                continue;
            }

            Agent__c best = candidates[0];
            for (Agent__c a : candidates) {
                if (load.get(a.User__c) < load.get(best.User__c)) {
                    best = a;
                }
            }
            b.Assigned_Agent__c = best.User__c;
            load.put(best.User__c, load.get(best.User__c) + 1);
        }
    }
}