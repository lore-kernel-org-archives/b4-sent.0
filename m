From: James Sawyer <james@jamessawyer.co.uk>
Date: Wed, 09 Dec 2026 14:28:02 +0000
Subject: [PATCH v2] ceph: bound the split lists in a snap message before
 skipping them
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261209-ceph-snap-split-bound-v2-1-af9b14c7ed23@jamessawyer.co.uk>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/4WNTQ6CMBBGr0JmbUnbBBBX3sOwaMsgRW2bDqCEc
 HcLHsDly/fzViCMFgku2QoRZ0vWuwTylIHplbsjs21ikFyWQvKaGQw9I6cCo/C0I9N+ci3Tnak
 0FkZzVULahoid/Ry/t+bHNOkBzbif7Y3e0ujjcohnsff+OWbBRIp4q4pzUWusroN6IZF6Lxhz4
 /PpAc22bV/X/Cmc1AAAAA==
X-Change-ID: 20261209-ceph-snap-split-bound-bfc7be5cb0a6
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Xiubo Li <xiubo.li@clyso.com>, Viacheslav Dubeyko <slava@dubeyko.com>
Cc: Michael Bommarito <michael.bommarito@gmail.com>, 
 ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org, James Sawyer <james@jamessawyer.co.uk>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796826484; l=4302;
 i=james@jamessawyer.co.uk; s=20261203; h=from:subject:message-id;
 bh=4+rGcEKHtA1h1rz6sN0Z0+OBRP5hlNrU9M+QDQxPkiI=;
 b=gARfABHzmAkOWU3KWQpZ7OgimUDKOLcsq6sLi8lFy2K+bn3zMo/ETdUVcZkXRLxpxNoagiWD9
 WdeBplUh5qWAWV8aXzRx49+M7R1gvaGUK3t/+0th0uJfSXbUmcFw5sH
X-Developer-Key: i=james@jamessawyer.co.uk; a=ed25519;
 pk=97d0xHacZOmlJXs5Pj8Vv8mVWW2CBNhqBLMVT3VQjis=
X-Endpoint-Received: by B4 Relay for james@jamessawyer.co.uk/20261203 with auth_id=1733
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ceph_handle_snap() reads num_split_inos and num_split_realms from the
MDS message into plain ints and moves the decode cursor over both lists
without checking them against the message:

	split_inos = p;
	p += sizeof(u64) * num_split_inos;
	split_realms = p;
	p += sizeof(u64) * num_split_realms;
	ceph_decode_need(&p, e, sizeof(*ri), bad);

(and the same two additions in the non-split branch).

A count with the top bit set is negative, so the size_t multiply moves
p backwards, up to 16 GiB below the message. ceph_decode_need() cannot
catch that: ceph_has_room() checks "end >= *p && n <= end - *p", which
holds for any p below end. ceph_update_snap_trace() then reads realm
info through the wild pointer.

Opposite-signed counts can also cancel out, leaving p back inside the
message. The sizeof(*ri) check then passes, and the split loop reads
split_inos[0..num_split_inos-1] past the end of the front buffer.

Treat both counts as u32 and check that both lists fit in the message,
using saturating arithmetic so 32-bit builds cannot wrap, before either
branch moves p.

Reproduced on a stock 7.0 kernel with a fake MDS. In the non-split
case (op UPDATE, num_split_inos = 0x80000000) ceph_update_snap_trace()
faulted with the cursor 0x400000000 below the message. In the split
case (num_split_inos = N, num_split_realms = -N) the split loop read
past the front buffer and faulted in ceph_handle_snap(). With this
patch both messages are rejected with "corrupt snap message from mds0".

This issue was found and the fix written with AI assistance.

Fixes: 963b61eb041e ("ceph: snapshot management")
Fixes: 4cafd0400bcb ("ceph: force updating the msg pointer in non-split case")
Reported-by: Michael Bommarito <michael.bommarito@gmail.com>
Link: https://lore.kernel.org/all/CAJJ9bXzUcYt5hT8ejxbFW0QwwHdQS=N_RmG8ZnU07=E2_L_P1g@mail.gmail.com/
Suggested-by: Viacheslav Dubeyko <slava@dubeyko.com>
Cc: stable@vger.kernel.org
Signed-off-by: James Sawyer <james@jamessawyer.co.uk>
---
Notes for reviewers (not for the commit):
- This takes over Michael Bommarito's patch from May, with his agreement
  (https://lore.kernel.org/all/CAJJ9bXzUcYt5hT8ejxbFW0QwwHdQS=N_RmG8ZnU07=E2_L_P1g@mail.gmail.com/).
  It follows Slava's suggestion in that thread: one combined size_add()
  check over both lists, done before either branch moves p.
- On the points raised on that version: it does not change the loop
  variable i, and the counts become u32, so a negative value can no
  longer move p backwards. I have not added a KUnit test. I'm happy to add
  one in a follow-up if you want it.
- Found and fixed with AI assistance, per
  Documentation/process/coding-assistants.rst. The fake-MDS harness and the
  stock-kernel reproductions are available on request.
---
Changes in v2:
- Add the missing Signed-off-by. No code change.
- Link to v1: https://patch.msgid.link/20261209-ceph-snap-split-bound-v1-1-ce0da5859be7@jamessawyer.co.uk
---
 fs/ceph/snap.c | 12 +++++++++++-
 1 file changed, 11 insertions(+), 1 deletion(-)

diff --git a/fs/ceph/snap.c b/fs/ceph/snap.c
index 895968ab6a1f..d9771856fd66 100644
--- a/fs/ceph/snap.c
+++ b/fs/ceph/snap.c
@@ -1030,7 +1030,7 @@ void ceph_handle_snap(struct ceph_mds_client *mdsc,
 	void *p = msg->front.iov_base;
 	void *e = p + msg->front.iov_len;
 	struct ceph_mds_snap_head *h;
-	int num_split_inos, num_split_realms;
+	u32 num_split_inos, num_split_realms;
 	__le64 *split_inos = NULL, *split_realms = NULL;
 	int i;
 	int locked_rwsem = 0;
@@ -1051,6 +1051,16 @@ void ceph_handle_snap(struct ceph_mds_client *mdsc,
 	trace_len = le32_to_cpu(h->trace_len);
 	p += sizeof(*h);
 
+	/*
+	 * Both the split and non-split paths below step over the two
+	 * lists, so make sure they fit in the message before either
+	 * moves p.
+	 */
+	ceph_decode_need(&p, e,
+			 size_add(array_size(num_split_inos, sizeof(u64)),
+				  array_size(num_split_realms, sizeof(u64))),
+			 bad);
+
 	doutc(cl, "from mds%d op %s split %llx tracelen %d\n", mds,
 	      ceph_snap_op_name(op), split, trace_len);
 

---
base-commit: b83b037f934ea2bca81cc159e11e6814bb435ac7
change-id: 20261209-ceph-snap-split-bound-bfc7be5cb0a6

Best regards,
--  
James Sawyer <james@jamessawyer.co.uk>

