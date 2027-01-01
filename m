From: Daejun Park <daejun7.park@samsung.com>
Subject: [PATCH v4 0/2] xfs: fix pNFS layouts over delalloc and in-flight
 direct I/O
Date: Fri, 01 Jan 2027 23:05:35 +0900
Message-Id: <20270101-xfs-pnfs-delalloc-eof-v4-0-60e8e2cb3dcf@samsung.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAK+yN2sC/4XNzQrCMAzA8VcZPRtp0w+dJ99DPLRdpoW5jlXHZ
 Ozd7byoiHgJ/AP5ZWKJ+kCJ7YqJ9TSEFGKbQ60K5s+2PRGEKjdDjkYINDDWCbo2j4oa2zTRA8U
 aNtpJNNySd57l266nOoxP93DMfQ7pGvv7880glu0/cRAgQPOyIrcpLWq9T/aSbu1p7eOFLeaAL
 wdR/HIwO9YotXUoyenq25FvjuS/HAkcPFdklHHcOvp05nl+ABMZn79MAQAA
To: Carlos Maiolino <cem@kernel.org>, linux-xfs@vger.kernel.org
Cc: "Darrick J. Wong" <djwong@kernel.org>, Dave Chinner <dgc@kernel.org>, 
 Christoph Hellwig <hch@lst.de>, Josef Bacik <josef@bacik.io>, 
 Chuck Lever <cel@kernel.org>, Jeff Layton <jlayton@kernel.org>, 
 linux-nfs@vger.kernel.org, linux-kernel@vger.kernel.org, pdaejun@gmail.com, 
 stable@vger.kernel.org, Daejun Park <daejun7.park@samsung.com>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798812335; l=1844;
 i=daejun7.park@samsung.com; s=20261006; h=from:subject:message-id;
 bh=NKumdMJP19tWc85hgjlJBHWVipxOQgaZqAwQCa1IKd0=;
 b=Lj3N3RaOvLPuy4Po7JBmCS8rtVT46tnCHHSQYLifEY/j50tZ3agQ43s/sYnWkq3+coGJ26mL7
 uhjVE8jthQqBi8c/eKPFWID9LEjWJ6jYIPsdX3c7bEjdOJo1Cr6XBbA
X-Developer-Key: i=daejun7.park@samsung.com; a=ed25519;
 pk=4yUfDqGRZTIj0Ik43z1GoMZRWCNm/rgX6uJuM9dtNIg=
X-Endpoint-Received: by B4 Relay for daejun7.park@samsung.com/20261006 with auth_id=1122
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

LAYOUTCOMMIT can cut off the server's finished direct append. LAYOUTGET
can miss blocks a direct write fills, and warns over delalloc past EOF.

Tested with modified pynfs and generic/013, 075, 091, 112, 127, 263 over
pNFS. Failing without the series too:
 - BLOCK3, GETDLIST1 (skips GETDINFO1): test bugs.
 - CSID7: wants files layouts.
 - GETLAYOUT1 (skips LAYOUTRET1-3), our BLOCKMAX1: need "nfsd: stop a
   block layout at the maximum file size". LAYOUTRET1 then hits a test
   bug, LAYOUTRET3 NFS4ERR_NOFILEHANDLE.
 - 075, 112, 127 over NFSv4.2: need client commit 1066b688443b
   ("pnfs/blocklayout: don't let a READ layout hide written extents") and
   v1 of "NFSv4/pNFS: prevent i_size regression while layoutcommit is
   outstanding".

Context conflicts with fs-verity v23.

Still open: LAYOUTCOMMIT can leave delalloc inside EOF, and folios
cached with the old EOF can overwrite client appends, lose stores into
holes, or expose older stores past EOF.

Changes in v4:
 - Refuse the layout, like the base. v2 freed the blocks, losing an
   append in 3/3 runs (1 KiB blocks, one-block free extents, error tag
   bmap_alloc_minlen_extent). Refusing only helps while delalloc exists.
 - Keep the eofblocks tag for blockgc. Christoph asked to clear it.
 - Drop v3's LAYOUTCOMMIT changes except the wait. Its punch could lose
   later stores through existing mappings.

---
Daejun Park (2):
      xfs: wait for direct I/O in the pNFS layout operations
      xfs: refuse a pNFS layout over delalloc past EOF without a warning

 fs/xfs/xfs_pnfs.c | 25 +++++++++++++++++++++++--
 1 file changed, 23 insertions(+), 2 deletions(-)
---
base-commit: 22d6f14a698a1c2d5cc96be523c466e928016272
change-id: 20261126-xfs-pnfs-delalloc-eof-75b3260aecbc

Best regards,
-- 
Daejun Park <daejun7.park@samsung.com>

