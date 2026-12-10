From: James Sawyer <james@jamessawyer.co.uk>
Date: Thu, 10 Dec 2026 12:02:12 +0000
Subject: [PATCH v3] ceph: bound the split lists in a snap message before
 skipping them
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-ceph-snap-split-bound-v3-1-369459ed2abf@jamessawyer.co.uk>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/42NQQ6CMBBFr0K6toQWAXHlPYyLtgxS1NJ0oEoId
 7fFrYkuX+bPewtBcBqQHJOFOPAa9WAC5LuEqE6YK1DdBCY84yXjWU0V2I6iEZaiveuRymEyDZW
 tqiQUSmaiJOHXOmj1a/OeLx/GSfagxiiLi07jOLh5C3sWd78anlEWTlkjikNRS6hOvXgAonjO4
 FI1pNONxJbnf9l4sIm2lmyvKmh4/s22rusbIpWZ3SIBAAA=
X-Change-ID: 20261209-ceph-snap-split-bound-bfc7be5cb0a6
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Xiubo Li <xiubo.li@clyso.com>, Viacheslav Dubeyko <slava@dubeyko.com>
Cc: Michael Bommarito <michael.bommarito@gmail.com>, 
 ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org, James Sawyer <james@jamessawyer.co.uk>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796904131; l=6686;
 i=james@jamessawyer.co.uk; s=20261203; h=from:subject:message-id;
 bh=9Rr1zb1o6d0NWaqQYfEL7v6E7TV2Wci2Czjo/dixXQo=;
 b=IbMCIpZ42jVEKKCZysVooBpM0NIUk6IymDSQEmYQYr+F7YbJ0ispqBaIG9hPagIHPd63KI2uP
 LCULsYeYfpKBvqW65JjYIGhBBJZ3Sm3fKfZzu5+4wcHqmXUcRALFf25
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

Treat both counts as u32 and compute the size of both lists with
saturating arithmetic, so 32-bit builds cannot wrap. Check it before
either branch moves p:

- In the split case, reject the message, as the existing sizeof(*ri)
  check already did for lists that run past the end.
- In the non-split case, lists that do not fit used to move p past the
  end of the message, so ceph_update_snap_trace() rejected the trace,
  fenced I/O and blocklisted the client, and the MDS sessions were
  closed. Keep that recovery: leave p at the end of the message, so
  ceph_update_snap_trace() fails the same way.

Reproduced on a stock 7.0 kernel with a fake MDS. In the non-split
case (op UPDATE, num_split_inos = 0x80000000) ceph_update_snap_trace()
faulted with the cursor 0x400000000 below the message. In the split
case (num_split_inos = N, num_split_realms = -N) the split loop read
past the front buffer and faulted in ceph_handle_snap(). With this
patch the split message is rejected with "corrupt snap message from
mds0". The non-split message, and one with num_split_inos = 1000 in an
88-byte message, now get the same handling as a corrupt trace without
this patch: "error -5", "was blocklisted, do remount to continue"
and the WARN in ceph_update_snap_trace().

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
Changes in v3:
- Keep the I/O fencing and session close for a non-split message whose
  lists do not fit: leave p at the end of the message so that
  ceph_update_snap_trace() rejects the trace as before (Alex Markuze).
  Tested with a fake MDS on Ubuntu 7.0.0-48, loading fs/ceph from v7.0
  (ceph_handle_snap() is the same in mainline) unpatched, with v2 and
  with v3. An UPDATE with num_split_inos = 1000 in an 88-byte message
  gets "error -5", the blocklist and the WARN with v3, as unpatched; v2
  only logged "corrupt snap message". Split messages are rejected
  without fencing in all three, as before.
- Link to v2: https://patch.msgid.link/20261209-ceph-snap-split-bound-v2-1-af9b14c7ed23@jamessawyer.co.uk

Changes in v2:
- Add the missing Signed-off-by. No code change.
- Link to v1: https://patch.msgid.link/20261209-ceph-snap-split-bound-v1-1-ce0da5859be7@jamessawyer.co.uk
---
 fs/ceph/snap.c | 23 ++++++++++++++++++++---
 1 file changed, 20 insertions(+), 3 deletions(-)

diff --git a/fs/ceph/snap.c b/fs/ceph/snap.c
index 895968ab6a1f..c6cd4fa1d1c5 100644
--- a/fs/ceph/snap.c
+++ b/fs/ceph/snap.c
@@ -1030,7 +1030,8 @@ void ceph_handle_snap(struct ceph_mds_client *mdsc,
 	void *p = msg->front.iov_base;
 	void *e = p + msg->front.iov_len;
 	struct ceph_mds_snap_head *h;
-	int num_split_inos, num_split_realms;
+	u32 num_split_inos, num_split_realms;
+	size_t split_len;
 	__le64 *split_inos = NULL, *split_realms = NULL;
 	int i;
 	int locked_rwsem = 0;
@@ -1051,6 +1052,14 @@ void ceph_handle_snap(struct ceph_mds_client *mdsc,
 	trace_len = le32_to_cpu(h->trace_len);
 	p += sizeof(*h);
 
+	/*
+	 * Both paths below step over the two lists. size_add() and
+	 * array_size() saturate, so bogus counts fail the room checks
+	 * instead of wrapping.
+	 */
+	split_len = size_add(array_size(num_split_inos, sizeof(u64)),
+			     array_size(num_split_realms, sizeof(u64)));
+
 	doutc(cl, "from mds%d op %s split %llx tracelen %d\n", mds,
 	      ceph_snap_op_name(op), split, trace_len);
 
@@ -1066,6 +1075,7 @@ void ceph_handle_snap(struct ceph_mds_client *mdsc,
 		 * (with caps) and child realms that belong to the new
 		 * child.
 		 */
+		ceph_decode_need(&p, e, split_len, bad);
 		split_inos = p;
 		p += sizeof(u64) * num_split_inos;
 		split_realms = p;
@@ -1146,9 +1156,16 @@ void ceph_handle_snap(struct ceph_mds_client *mdsc,
 		 * Skip both lists just in case to ensure that 'p' is
 		 * positioned at the start of realm info, as expected by
 		 * ceph_update_snap_trace().
+		 *
+		 * If the lists do not fit, leave p at the end of the
+		 * message: ceph_update_snap_trace() then rejects the trace
+		 * as corrupt and fences I/O, and the MDS sessions are
+		 * closed below, as for any other corrupt trace.
 		 */
-		p += sizeof(u64) * num_split_inos;
-		p += sizeof(u64) * num_split_realms;
+		if (ceph_has_room(&p, e, split_len))
+			p += split_len;
+		else
+			p = e;
 	}
 
 	/*

---
base-commit: b83b037f934ea2bca81cc159e11e6814bb435ac7
change-id: 20261209-ceph-snap-split-bound-bfc7be5cb0a6

Best regards,
--  
James Sawyer <james@jamessawyer.co.uk>

