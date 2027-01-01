From: Alex Ainscow <aainscow@uk.ibm.com>
Date: Fri, 01 Jan 2027 23:40:26 +0000
Subject: [PATCH 2/6] libceph: decode CRUSH MSR tunables
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270101-libceph-crush-msr-v1-2-6ac953081b7b@uk.ibm.com>
References: <20270101-libceph-crush-msr-v1-0-6ac953081b7b@uk.ibm.com>
In-Reply-To: <20270101-libceph-crush-msr-v1-0-6ac953081b7b@uk.ibm.com>
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Xiubo Li <xiubo.li@clyso.com>, Viacheslav Dubeyko <slava@dubeyko.com>
Cc: Alejandro Pacheco <ale@alepacheco.dev>, ceph-devel@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Alex Ainscow <aainscow@uk.ibm.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798846836; l=1536;
 i=aainscow@uk.ibm.com; s=20261119; h=from:subject:message-id;
 bh=g4isIxDlqxpKF4pEgvEYXZutUo8NvK6B50a8feMFot0=;
 b=rjRig4Y6sMBLNVPiYpTIqQPm81L6U4EV7uUmiD0RdY/YCoGsNlpEHIM0Fs5vpgKRhSKW3bMwR
 dEKZ6ZYNxqsCHp5SmbIWLz+5nZsFRJavBTpF4p3S4oJvNZsvnpoD9xs
X-Developer-Key: i=aainscow@uk.ibm.com; a=ed25519;
 pk=VlrkYHn/ahAgYEx7wjI3JQeBO/6/uCw4k8oYcEnn6dE=
X-Endpoint-Received: by B4 Relay for aainscow@uk.ibm.com/20261119 with auth_id=1568
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

For a client with CRUSH_MSR, the CRUSH map carries two more tunables
after the choose_args: msr_descents and msr_collision_tries.  Decode
them, and default both to 100, as Ceph does, for maps without them.
MSR rules and their step opcodes already decode through the generic
rule path; the next patches map them.

Written with the help of Claude Code, an AI coding assistant.

Signed-off-by: Alex Ainscow <aainscow@uk.ibm.com>
---
 net/ceph/osdmap.c | 12 ++++++++++++
 1 file changed, 12 insertions(+)

diff --git a/net/ceph/osdmap.c b/net/ceph/osdmap.c
index 1b1d62e71462..67b1c9c782a3 100644
--- a/net/ceph/osdmap.c
+++ b/net/ceph/osdmap.c
@@ -479,6 +479,8 @@ static struct crush_map *crush_decode(void *pbyval, void *end)
         c->choose_local_fallback_tries = 5;
         c->choose_total_tries = 19;
 	c->chooseleaf_descend_once = 0;
+	c->msr_descents = 100;
+	c->msr_collision_tries = 100;
 
 	ceph_decode_need(p, end, 4*sizeof(u32), bad);
 	magic = ceph_decode_32(p);
@@ -692,6 +694,16 @@ static struct crush_map *crush_decode(void *pbyval, void *end)
 			goto fail;
 	}
 
+	if (*p != end) {
+		ceph_decode_need(p, end, 2 * sizeof(u32), bad);
+		c->msr_descents = ceph_decode_32(p);
+		c->msr_collision_tries = ceph_decode_32(p);
+		dout("crush decode tunable msr_descents = %d\n",
+		     c->msr_descents);
+		dout("crush decode tunable msr_collision_tries = %d\n",
+		     c->msr_collision_tries);
+	}
+
 done:
 	crush_finalize(c);
 	dout("crush_decode success\n");

-- 
Git-155)

