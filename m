From: Alex Ainscow <aainscow@uk.ibm.com>
Date: Fri, 01 Jan 2027 18:19:41 +0000
Subject: [PATCH v4 14/30] libceph: show pool migrations in debugfs
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270101-libceph-ec-direct-reads-pool-migration-v4-14-21712ffd582b@uk.ibm.com>
References: <20270101-libceph-ec-direct-reads-pool-migration-v4-0-21712ffd582b@uk.ibm.com>
In-Reply-To: <20270101-libceph-ec-direct-reads-pool-migration-v4-0-21712ffd582b@uk.ibm.com>
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Xiubo Li <xiubo.li@clyso.com>, Viacheslav Dubeyko <slava@dubeyko.com>
Cc: Jeff Layton <jlayton@kernel.org>, Kees Cook <kees@kernel.org>, 
 "Gustavo A. R. Silva" <gustavoars@kernel.org>, 
 Alejandro Pacheco <ale@alepacheco.dev>, 
 Daolong Zhang <dlzhangak@isoftstone.com>, ceph-devel@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-hardening@vger.kernel.org, 
 Alex Ainscow <aainscow@uk.ibm.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798827588; l=1393;
 i=aainscow@uk.ibm.com; s=20261119; h=from:subject:message-id;
 bh=7XCiGqlxDpwxp1j1/f5/hOX/UMs6pxwrEjazUgrRY/Q=;
 b=4RUGNw0e5XzNDB/h7lxXOJUgygue19ZSQW+uXpZUZEjH80B3KI78UYvfTmbE5qm5lhwni8m0N
 qsjhh8LQxwvA6NOFQNF+OC/Eu+z7Cm/pKFjgktZmp77MCWVH87Kzug0
X-Developer-Key: i=aainscow@uk.ibm.com; a=ed25519;
 pk=VlrkYHn/ahAgYEx7wjI3JQeBO/6/uCw4k8oYcEnn6dE=
X-Endpoint-Received: by B4 Relay for aainscow@uk.ibm.com/20261119 with auth_id=1568
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

List the pools that take part in a migration in the osdmap file, with
their source, target and root, the lowest PG that has migrated and the
PGs migrating now.

Written with the help of Claude Code, an AI coding assistant.

Reviewed-by: Xiubo Li <xiubo.li@clyso.com>
Tested-by: Xiubo Li <xiubo.li@clyso.com>
Signed-off-by: Alex Ainscow <aainscow@uk.ibm.com>
---
 net/ceph/debugfs.c | 11 +++++++++++
 1 file changed, 11 insertions(+)

diff --git a/net/ceph/debugfs.c b/net/ceph/debugfs.c
index f0aa4631cf6e..cd0c72ab59df 100644
--- a/net/ceph/debugfs.c
+++ b/net/ceph/debugfs.c
@@ -83,6 +83,17 @@ static int osdmap_show(struct seq_file *s, void *p)
 			   pi->pg_num, pi->pg_num_mask, pi->flags,
 			   pi->last_force_request_resend, pi->read_tier,
 			   pi->write_tier);
+		if (pi->migration_src < 0 && pi->migration_target < 0 &&
+		    pi->migration_root < 0)
+			continue;
+
+		seq_printf(s, "pool_migration %lld src %lld target %lld root %lld lowest_migrated_pg %x migrating_pgs [",
+			   pi->id, pi->migration_src, pi->migration_target,
+			   pi->migration_root, pi->lowest_migrated_pg);
+		for (i = 0; i < pi->num_migrating_pgs; i++)
+			seq_printf(s, "%s%x", (i == 0 ? "" : ","),
+				   pi->migrating_pgs[i]);
+		seq_puts(s, "]\n");
 	}
 	for (i = 0; i < map->max_osd; i++) {
 		struct ceph_entity_addr *addr = &map->osd_addr[i];

-- 
Git-155)

