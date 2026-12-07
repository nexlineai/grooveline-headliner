package org.grooveline.headliner;

import android.app.Activity;
import android.os.Bundle;

import com.google.android.play.core.review.ReviewInfo;
import com.google.android.play.core.review.ReviewManager;
import com.google.android.play.core.review.ReviewManagerFactory;

/**
 * Google Play's in-app review sheet. The web game opens this invisible screen with the link
 * intent://review#Intent;scheme=headliner;package=org.grooveline.headliner;end after a milestone
 * night (web/src/app.ts). Play decides whether the sheet really shows (it has its own quota and
 * stays away from people who already rated); either way this screen closes itself.
 */
public class ReviewActivity extends Activity {
    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        ReviewManager manager = ReviewManagerFactory.create(this);
        manager.requestReviewFlow().addOnCompleteListener(request -> {
            if (!request.isSuccessful() || isFinishing()) {
                finish();
                return;
            }
            ReviewInfo info = request.getResult();
            manager.launchReviewFlow(this, info).addOnCompleteListener(done -> finish());
        });
    }
}
