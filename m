From: Ernest Borowski <ernest.borowski.git@proton.me>
Subject: [PATCH v6 0/2] btrfs: do not split COW direct writes at old extent
 boundaries
Date: Wed, 09 Dec 2026 19:39:45 +0100
Message-Id: <20261209-btrfs-cow-dio-extent-split-v6-0-8204ecc8509a@proton.me>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/43OTW7DIBCG4atErDsVxhibrnqPqguGn4aqBQuom
 yry3QvJxvLCyvIbjR69V5Jt8jaTl9OVJLv47GOoQzydiD6r8GHBm7oJo0x0jHLAklwGHX/B+Aj
 2UmwokOcvX0AJR43CjqIxpAJzss5fbvjb+33nH/y0ujSxfaDKFjCpoM/tdLddTBAq3B7OPpeY/
 m55S9egh0qWDjoYDcXRMmSoxeucYonh+duSVrKwLTUcUqxStNe8w14qN+Ce6reUOKR6oKBRWs5
 HOUkt9xTfUtMhxWvVZBTDYXLjZMyeGh6nhkppSZXgkrGRsi21rus/7y1Z6yMCAAA=
X-Change-ID: 20261204-btrfs-cow-dio-extent-split-a6f0dab10bdd
To: linux-btrfs@vger.kernel.org
Cc: David Sterba <dsterba@suse.com>, Chris Mason <mason@kernel.org>, 
 Qu Wenruo <wqu@suse.com>, Filipe Manana <fdmanana@suse.com>, 
 stable@vger.kernel.org, Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=4039;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=zgvlpy2K6XyhqczXDbv9QlFKudLLRYrVfVq925vcXOM=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmzJBUXHj6jOqkvfqz+57Kpc2fROft2gQzqdYsfPrpDf/
 Pz2Ih2ujlIWBjEuBlkxRZaO/zdCfEK+fVoWp9UHM4eVCWQIAxenAEzktxwjw4duvhDpuezab1Y+
 mnN22jvN0gjWZ8envEx/IMg8Z4Z70XpGhpkl69xjrsl6NmgH5N44uTpFo2LelWIpjY177llMzb3
 ziQEA
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Patch 1 lets a COW direct write map past the end of the extent it starts
in, so that rewriting a fragmented file allocates large extents again.
Patch 2 lets such a write start on a compressed extent instead
of falling back to buffered IO, as I offered in the v5 thread.

Test btrfs/366, in the fstests series sent after v1, covers patch 1.
At 16 KiB and 64 KiB node sizes the test fails without the patch and
passes with it.

---
Changes in v6:
- When a mapping goes past its first extent map, look for preallocated
  extents only when the inode has BTRFS_INODE_PREALLOC,
  as should_nocow() does for buffered writes. Other inodes no longer
  fill the extent map tree with maps that the new extent drops right
  away.
- On an inode with the flag, one write looks at each extent map once.
  A later mapping of the same write resumes the scan where the previous
  one stopped. A single 128 MiB direct write into free space in 4 KiB
  holes (v5 measured 1 MiB writes) took 17.2 s with v5 (329 million
  btrfs_get_extent() calls). It now takes 0.36 s with the flag (45184
  calls) and 0.34 s without it, against 0.67 s without the patch.
- New patch 2: a COW direct write that starts on a compressed extent
  no longer falls back to buffered IO.
- Link to v5: https://patch.msgid.link/20261208-btrfs-cow-dio-extent-split-v5-1-c90a64922702@proton.me

Changes in v5:
- Stop capping later mappings at the length of a short allocation, and
  drop the zoned special case with it (Qu). With free space in 4 KiB
  holes, a 128 MiB rewrite now looks up extent maps 137422 times instead
  of 34553 and takes 0.21 to 0.25 s instead of 0.18 to 0.19 s (3 runs
  each).
- Compressed extents no longer end a COW mapping, since the write
  replaces whole blocks and never reads them (Qu). Only a preallocated
  extent ends it now. The inline extent check is gone too, since
  the tree checker only allows an inline extent at offset 0.
- Keep only the first paragraph of the function comment, and add a short
  comment at the preallocated check (Qu).
- Rebased onto for-next 37494188799.
- Link to v4: https://patch.msgid.link/20261208-btrfs-cow-dio-extent-split-v4-1-8da2b58f78dd@proton.me

Changes in v4:
- Sent on its own, without the nbytes fixes of v3.
- On a zoned filesystem, do not cap the later mappings of a write after
  a short allocation, since the allocation may only have filled the rest
  of the active zone.
- Commit message: re-measured file extent item counts. The v3 counts
  also included key pointers in internal nodes.
- Rebased onto for-next c1cd84c09d57.
- Link to v3: https://patch.msgid.link/20261206-btrfs-cow-dio-extent-split-v3-3-cb9e447989c9@proton.me

Changes in v3:
- Cap a COW mapping at fs_info->max_extent_size.
- After a short allocation, cap the later mappings of the same write
  at that length (in a 128 MiB rewrite into 4 KiB free space holes,
  35318 extent map lookups against 294169 in v2 and 32768 unpatched).
- cond_resched() in the extent map walk.
- Extent counts instead of throughput in the commit message.
- Link to v2: https://patch.msgid.link/20261205-btrfs-cow-dio-extent-split-v2-1-03c41b39af5b@proton.me

Changes in v2:
- Fixes: points to f85781fb505e instead of e9b7b9d9e78e (Qu).
- Shorter commit message; no code change.
- Cc: stable stays at 7.3+ (the patch uses extent map helpers renamed
  in 6.16).
- Rebased onto for-next 14c2fa7e3d.
- Link to v1: https://patch.msgid.link/20261204-btrfs-cow-dio-extent-split-v1-1-7d0b7e2b2bc6@proton.me

---
Ernest Borowski (2):
      btrfs: do not split COW direct writes at old extent boundaries
      btrfs: let COW direct writes start on a compressed extent

 fs/btrfs/direct-io.c | 88 ++++++++++++++++++++++++++++++++++++++++++++++++++--
 1 file changed, 85 insertions(+), 3 deletions(-)
---
base-commit: 37494188799bfe4da990920396a7e2f9cefcf0d9
change-id: 20261204-btrfs-cow-dio-extent-split-a6f0dab10bdd

Best regards,
--  
Ernest Borowski <ernest.borowski.git@proton.me>

