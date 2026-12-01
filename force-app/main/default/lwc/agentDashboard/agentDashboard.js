import { LightningElement, wire } from 'lwc';
import getSummary from '@salesforce/apex/AgentDashboardController.getSummary';

export default class AgentDashboard extends LightningElement {
    @wire(getSummary) summary;

    get data() {
        return this.summary.data;
    }

    get hasData() {
        return !!this.summary.data;
    }

    get deals() {
        return (this.summary.data?.recentDeals || []).map((d) => ({
            id: d.Id,
            name: d.Name,
            propertyName: d.Property__r ? d.Property__r.Name : '',
            salePrice: d.Sale_Price__c,
            commission: d.Commission__c
        }));
    }

    get hasDeals() {
        return this.deals.length > 0;
    }

    get outcomes() {
        return (this.summary.data?.visitsByOutcome || []).map((o) => ({
            key: o.outcome,
            label: o.outcome,
            count: o.count
        }));
    }

    get hasOutcomes() {
        return this.outcomes.length > 0;
    }
}