From: Xiubo Li <xiubo.li@clyso.com>
Date: Fri, 25 Dec 2026 12:55:31 +0100
Subject: [PATCH 05/11] fscache: mark an object dirty that is opened for
 writing during lookup
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261225-cachefiles-state-v1-5-583240f65562@clyso.com>
References: <20261225-cachefiles-state-v1-0-583240f65562@clyso.com>
In-Reply-To: <20261225-cachefiles-state-v1-0-583240f65562@clyso.com>
To: David Howells <dhowells@redhat.com>, Paulo Alcantara <pc@manguebit.org>, 
 "Christian Brauner (Amutable)" <brauner@kernel.org>
Cc: netfs@lists.linux.dev, linux-fsdevel@vger.kernel.org, 
 ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Xiubo Li <xiubo.li@clyso.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798199734; l=1587;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=9CBH/45bed8fFKJyW1gsYX4jRmFIJfk4wD/L9ekKQFs=;
 b=yAfk2PmtxgxXjuUncjq1ZKy2jAo3jmrpQMOYsvxQNj9aCYsOQXuA4itlE/kkhrrl8o9XPs5cc
 Csh1hQdCuakAtA1mC1KNquE4phDZe/jsexM12zDG0i2DDRw3EesqV/1
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When a cookie is used for writing, the object is marked dirty on disk, so
that it isn't trusted after a crash.  If the cookie is still being looked
up because of an earlier user that only reads, FSCACHE_COOKIE_LOCAL_WRITE
is set, but nothing asks for the object to be prepared for writing.  It
stays marked clean on disk while it is modified.

Set FSCACHE_COOKIE_DO_PREP_TO_WRITE as well.  The state machine looks at
it when the lookup is done.

Opening 40 cached files on ceph read-only and read-write right after that
marked 10 of them dirty before, and all 40 with this patch.

Fixes: 12bb21a29c19 ("fscache: Implement cookie user counting and resource pinning")
Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
 fs/netfs/fscache_cookie.c | 6 ++++--
 1 file changed, 4 insertions(+), 2 deletions(-)

diff --git a/fs/netfs/fscache_cookie.c b/fs/netfs/fscache_cookie.c
index 5a226f9cbdea..062ef091721f 100644
--- a/fs/netfs/fscache_cookie.c
+++ b/fs/netfs/fscache_cookie.c
@@ -595,8 +595,10 @@ void __fscache_use_cookie(struct fscache_cookie *cookie, bool will_modify)
 
 	case FSCACHE_COOKIE_STATE_LOOKING_UP:
 	case FSCACHE_COOKIE_STATE_CREATING:
-		if (will_modify)
-			set_bit(FSCACHE_COOKIE_LOCAL_WRITE, &cookie->flags);
+		/* The lookup prepares the object for writing when it's done. */
+		if (will_modify &&
+		    !test_and_set_bit(FSCACHE_COOKIE_LOCAL_WRITE, &cookie->flags))
+			set_bit(FSCACHE_COOKIE_DO_PREP_TO_WRITE, &cookie->flags);
 		break;
 	case FSCACHE_COOKIE_STATE_ACTIVE:
 	case FSCACHE_COOKIE_STATE_INVALIDATING:

-- 
2.53.0

