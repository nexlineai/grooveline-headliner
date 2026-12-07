package org.grooveline.headliner;

import com.google.androidbrowserhelper.playbilling.digitalgoods.DigitalGoodsRequestHandler;

/**
 * Chrome talks to the app through this service. The Digital Goods handler lets the web game ask
 * Google Play for the career's price and the player's purchases (window.getDigitalGoodsService).
 */
public class DelegationService extends com.google.androidbrowserhelper.trusted.DelegationService {
    @Override
    public void onCreate() {
        super.onCreate();
        registerExtraCommandHandler(new DigitalGoodsRequestHandler(getApplicationContext()));
    }
}
