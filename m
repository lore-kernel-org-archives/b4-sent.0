From: Xiubo Li <xiubo.li@clyso.com>
Date: Fri, 25 Dec 2026 12:55:28 +0100
Subject: [PATCH 02/11] cachefiles: lower read_limit when the backing file
 is shortened
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261225-cachefiles-state-v1-2-583240f65562@clyso.com>
References: <20261225-cachefiles-state-v1-0-583240f65562@clyso.com>
In-Reply-To: <20261225-cachefiles-state-v1-0-583240f65562@clyso.com>
To: David Howells <dhowells@redhat.com>, Paulo Alcantara <pc@manguebit.org>, 
 "Christian Brauner (Amutable)" <brauner@kernel.org>
Cc: netfs@lists.linux.dev, linux-fsdevel@vger.kernel.org, 
 ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Xiubo Li <xiubo.li@clyso.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798199734; l=1211;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=Gxr2Xom3J2t09NpQyP7+RC6IEToKJvU4MDZ17aLjS7g=;
 b=g1VaBAxOmwhpKjvwslGiNHkmB+HfzWZ8ajTjGC7EE5c2p0kegWpSlnlo+AQK9FVGfv1thzOhY
 jlqkgVaSFvLCq0543oqbdJu872zxecDrKMuy0HDsUkx6hGEf9batFCy
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

read_limit says up to where an object with CACHEFILES_CONTENT_ALL has
data.  It isn't lowered when the file is truncated.  When the file grows
again, the part that was cut off is still taken for cached, but reading it
from the backing file hits the EOF, and the read fails:

  - ceph mount with "fsc", read a file of 1M, drop the page cache
  - ftruncate() to 102405, write 200k there: ENODATA

Lower read_limit together with the size of the backing file.

Fixes: c990057233d1 ("cachefiles: Don't rely on backing fs storage map for most use cases")
Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
 fs/cachefiles/interface.c | 3 +++
 1 file changed, 3 insertions(+)

diff --git a/fs/cachefiles/interface.c b/fs/cachefiles/interface.c
index 0fbf305bd1dd..6013047001c2 100644
--- a/fs/cachefiles/interface.c
+++ b/fs/cachefiles/interface.c
@@ -198,6 +198,9 @@ static bool cachefiles_shorten_object(struct cachefiles_object *object,
 		}
 	}
 
+	/* What was cut off isn't cached any more, even if the file grows. */
+	if (atomic64_read(&object->read_limit) > dio_size)
+		atomic64_set(&object->read_limit, dio_size);
 	object->object_size = new_size;
 	return true;
 }

-- 
2.53.0

