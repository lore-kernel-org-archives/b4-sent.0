From: Alex Ainscow <aainscow@uk.ibm.com>
Date: Tue, 22 Dec 2026 16:08:29 +0000
Subject: [PATCH v3 28/30] ceph: follow pool migrations in the layout and
 data location ioctls
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-libceph-ec-direct-reads-pool-migration-v3-28-a0d2eba46bc1@uk.ibm.com>
References: <20261222-libceph-ec-direct-reads-pool-migration-v3-0-a0d2eba46bc1@uk.ibm.com>
In-Reply-To: <20261222-libceph-ec-direct-reads-pool-migration-v3-0-a0d2eba46bc1@uk.ibm.com>
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Xiubo Li <xiubo.li@clyso.com>, Viacheslav Dubeyko <slava@dubeyko.com>
Cc: Jeff Layton <jlayton@kernel.org>, Kees Cook <kees@kernel.org>, 
 "Gustavo A. R. Silva" <gustavoars@kernel.org>, 
 Alejandro Pacheco <ale@alepacheco.dev>, 
 Daolong Zhang <dlzhangak@isoftstone.com>, ceph-devel@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-hardening@vger.kernel.org, 
 Alex Ainscow <aainscow@uk.ibm.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797955784; l=3053;
 i=aainscow@uk.ibm.com; s=20261119; h=from:subject:message-id;
 bh=2M8KYc+m5wVJUQsNZu1B3NZ3pYVivviKR9g3UnGBV5o=;
 b=KyRpAqvc2Dig4uo8HoLbQF8pgIswgsnMOVwX2bJ/Xhr/YPhePFzhNCZBhxye6su8n68b/UAK8
 UI8UGJuN3yRCTYUX/5MEChV6Zfofwea6+FHUOHC3JeUF+HmrXjoLuW7
X-Developer-Key: i=aainscow@uk.ibm.com; a=ed25519;
 pk=VlrkYHn/ahAgYEx7wjI3JQeBO/6/uCw4k8oYcEnn6dE=
X-Endpoint-Received: by B4 Relay for aainscow@uk.ibm.com/20261119 with auth_id=1568
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

After a pool migration a file layout's pool is the source stub, which
holds none of the data, and the pool's name gives the migration
target's id.

CEPH_IOC_GET_DATALOC mapped the object in the stub, and so reported an
OSD that need not have it.  Map it in the pool that holds it now.

CEPH_IOC_SET_LAYOUT and CEPH_IOC_SET_LAYOUT_POLICY refused a pool that
the MDS map doesn't list, and the map keeps the id the pool was added
with, so the id a lookup of the pool's name gives got -EINVAL.  Accept
a pool of a data pool's migration chain and leave it to the MDS.

Written with the help of Claude Code, an AI coding assistant.

Reviewed-by: Xiubo Li <xiubo.li@clyso.com>
Tested-by: Xiubo Li <xiubo.li@clyso.com>
Signed-off-by: Alex Ainscow <aainscow@uk.ibm.com>
---
 fs/ceph/ioctl.c | 32 ++++++++++++++++++++++++--------
 1 file changed, 24 insertions(+), 8 deletions(-)

diff --git a/fs/ceph/ioctl.c b/fs/ceph/ioctl.c
index 12cb50e0a166..a7dc4bd4606d 100644
--- a/fs/ceph/ioctl.c
+++ b/fs/ceph/ioctl.c
@@ -38,7 +38,9 @@ static long ceph_ioctl_get_layout(struct file *file, void __user *arg)
 static long __validate_layout(struct ceph_mds_client *mdsc,
 			      struct ceph_ioctl_layout *l)
 {
-	int i, err;
+	struct ceph_osd_client *osdc = &mdsc->fsc->client->osdc;
+	u64 *pools, root;
+	int i, n, err;
 
 	/* validate striping parameters */
 	if ((l->object_size & ~PAGE_MASK) ||
@@ -47,15 +49,28 @@ static long __validate_layout(struct ceph_mds_client *mdsc,
 	     ((unsigned)l->object_size % (unsigned)l->stripe_unit)))
 		return -EINVAL;
 
-	/* make sure it's a valid data pool */
+	/*
+	 * make sure it's a valid data pool: after a pool migration the pool's
+	 * name gives the migration target's id, while the MDS map keeps the
+	 * id the pool was added with, so compare their migration chains
+	 */
 	mutex_lock(&mdsc->mutex);
+	n = mdsc->mdsmap->m_num_data_pg_pools;
+	pools = kmemdup_array(mdsc->mdsmap->m_data_pg_pools, n,
+			      sizeof(*pools), GFP_KERNEL);
+	mutex_unlock(&mdsc->mutex);
+	if (!pools)
+		return -ENOMEM;
+
 	err = -EINVAL;
-	for (i = 0; i < mdsc->mdsmap->m_num_data_pg_pools; i++)
-		if (mdsc->mdsmap->m_data_pg_pools[i] == l->data_pool) {
+	down_read(&osdc->lock);
+	root = ceph_pg_pool_migration_root(osdc->osdmap, l->data_pool);
+	for (i = 0; i < n && err; i++)
+		if (ceph_pg_pool_migration_root(osdc->osdmap,
+						pools[i]) == root)
 			err = 0;
-			break;
-		}
-	mutex_unlock(&mdsc->mutex);
+	up_read(&osdc->lock);
+	kfree(pools);
 	if (err)
 		return err;
 
@@ -219,7 +234,8 @@ static long ceph_ioctl_get_dataloc(struct file *file, void __user *arg)
 	oloc.pool_ns = ceph_try_get_string(ci->i_layout.pool_ns);
 	ceph_oid_printf(&oid, "%s", dl.object_name);
 
-	r = ceph_object_locator_to_pg(osdc->osdmap, &oid, &oloc, &pgid);
+	/* after a pool migration the layout's pool is a source stub */
+	r = ceph_object_locator_to_current_pg(osdc->osdmap, &oid, &oloc, &pgid);
 
 	ceph_oloc_destroy(&oloc);
 	if (r < 0) {

-- 
Git-155)

