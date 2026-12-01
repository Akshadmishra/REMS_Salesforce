import { LightningElement, wire } from 'lwc';
import searchProperties from '@salesforce/apex/PropertyController.searchProperties';

export default class PropertyList extends LightningElement {
    territory = null;
    propertyType = null;
    minPrice = null;
    maxPrice = null;

    @wire(searchProperties, {
        territory: '$territory',
        propertyType: '$propertyType',
        minPrice: '$minPrice',
        maxPrice: '$maxPrice'
    })
    properties;

    handleFilterChanged(event) {
        const { territory, propertyType, minPrice, maxPrice } = event.detail;

        this.territory = territory || null;
        this.propertyType = propertyType || null;
        this.minPrice = minPrice === '' ? null : Number(minPrice);
        this.maxPrice = maxPrice === '' ? null : Number(maxPrice);
    }
}