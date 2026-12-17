From: Xiubo Li <xiubo.li@clyso.com>
Subject: [PATCH 0/3] libceph, ceph: don't trust what an OSD says about a
 read
Date: Thu, 17 Dec 2026 06:28:36 +0100
Message-Id: <20261217-ceph-osd-read-result-v1-0-7267069bd580@clyso.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQqDQAyF4atI1gY6Q63iVcTFNIk1pahMVATx7
 o528+BbvH8Hk6hiUGc7RFnVdBwSXJ4B9WH4CCong3/4l/OuRJKpx9EYo4RrbPnNWDJVTEVXFfy
 EdJ2idLrd2ab925b3V2i+WnAcJ5l9tTV4AAAA
X-Change-ID: 20261217-ceph-osd-read-result-7dc8dc5f85d4
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>
Cc: ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Xiubo Li <xiubo.li@clyso.com>, stable@vger.kernel.org, 
 OpenSec Intelligence <security@opensec.in>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797485332; l=2077;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=cSrOC53pzLnU0FTbWSf4/b79Wpi9MphP33iMcvXqtzs=;
 b=AfCxwkNNOdQl9gGAQK6UOC81/j1angljTCM+NesCuiVapYZIBge6pqYmSljTAwXR/3/PTksMA
 iI82O+0ctPGDjTiEIC1OX1WOQIk6TpHmGD8dZjuraTNjGlDQJuAVftO
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A broken or malicious OSD, or anyone on the path when auth is none,
can make the CephFS client crash, hand stale kernel memory to an
unprivileged reader, or return wrong data, through three things the
client takes from an OSD reply to a read without checking them:

 1. A sparse read reply without data leaves the extent map
    uninitialized, and the callers work out the bytes read from it.
 2. Error codes no OSD sends, such as kernel-internal codes or
    -EOLDSNAPC for a read, reach a BUG_ON in ceph_aio_complete_req()
    or in new_sync_read().
 3. The result of a READ is taken as the number of bytes read, beyond
    what the reply carried: an out-of-bounds copy in
    __ceph_sync_read(), a NULL dereference and a use-after-free in
    netfs, stale kernel memory returned by sync and buffered reads.

Patch 3 is for a report sent privately to security@kernel.org by
OpenSec Intelligence, who agreed to have it fixed in public.  The fix
they suggested compares the result with the requested length; that
still lets a result between the data the reply carried and the
requested length hand stale kernel memory to the reader, so patch 3
compares with op->outdata_len instead.  Patches 1 and 2 came out of
reviewing patch 3.

Each patch carries its test results.  They come from a KASAN kernel
against a vstart cluster, with test-only fault injection in libceph
that is not part of the series.

Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
Xiubo Li (3):
      libceph: fail a SPARSE_READ reply that carries no extent map
      libceph: don't pass on an OSD reply result that can't be right
      ceph: don't trust the result of an OSD read beyond the data it carried

 fs/ceph/addr.c        |  4 ++++
 fs/ceph/file.c        | 10 ++++++++++
 net/ceph/osd_client.c | 41 ++++++++++++++++++++++++++++++++++++++++-
 3 files changed, 54 insertions(+), 1 deletion(-)
---
base-commit: 52117d176e394dade7c2ef9d39db3d623f0d92cc
change-id: 20261217-ceph-osd-read-result-7dc8dc5f85d4

Best regards,
--  
Xiubo Li <xiubo.li@clyso.com>

