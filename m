From: Daejun Park <daejun7.park@samsung.com>
Subject: [PATCH v3 0/4] xfs: fix pNFS layouts over delalloc and in-flight
 direct I/O
Date: Wed, 30 Dec 2026 18:47:34 +0900
Message-Id: <20261230-xfs-pnfs-delalloc-eof-v3-0-c04e646b0abe@samsung.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIADbTNGsC/4XNSw6CMBCA4auYrq2hAy3iynsYF30M0ARa0mqDI
 dzdwsa4MG4m+SeZbxYSMViM5HJYSMBko/UuR3k8EN1L1yG1JjeBAgRjIOjcRjq5PAwOchi8puh
 bWnNVgigkaqVJvp0Ctnbe3ds9d2/jw4fX/iaxbftPTIwyyovGoKobCZxfoxzj03Un7UeymQk+D
 gD75UB2pKiqs4ISFTffzrqub3zYviEEAQAA
To: Carlos Maiolino <cem@kernel.org>, linux-xfs@vger.kernel.org
Cc: "Darrick J. Wong" <djwong@kernel.org>, Dave Chinner <dgc@kernel.org>, 
 Christoph Hellwig <hch@lst.de>, Chuck Lever <cel@kernel.org>, 
 Jeff Layton <jlayton@kernel.org>, linux-nfs@vger.kernel.org, 
 linux-kernel@vger.kernel.org, pdaejun@gmail.com, stable@vger.kernel.org, 
 Daejun Park <daejun7.park@samsung.com>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798624054; l=1708;
 i=daejun7.park@samsung.com; s=20261006; h=from:subject:message-id;
 bh=wvHKga455TbPGDBVtvsEu+Jrwk0zn5TA+S+islhKLpU=;
 b=2dKIUCdPZ2Ox/q1Fp4d+nYRM1vxEWunMREdLxytnCdzBbkwIIhcY5XJ4aYemw6SYLNGuiMuey
 Mu3XujzOmZSAYs0n5MdcCsY8fNcajX2BDZ0WV4JIzjXCWZ85VQ0rvJz
X-Developer-Key: i=daejun7.park@samsung.com; a=ed25519;
 pk=4yUfDqGRZTIj0Ik43z1GoMZRWCNm/rgX6uJuM9dtNIg=
X-Endpoint-Received: by B4 Relay for daejun7.park@samsung.com/20261006 with auth_id=1122
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

In-flight direct I/O and delalloc past EOF give pNFS block clients wrong
layouts and sizes, and a page cached on the server can overwrite what a
client appended.

Patch 2 conflicts with patch 19 of the fs-verity series v23.

Changes in v3:
 - Split the wait from the punch, and add the LAYOUTCOMMIT fixes.
 - Share the punch and the tag clearing with xfs_free_eofblocks().
 - Skip the punch while the extents are not read in (Sashiko).
 - Do not take the AG lock if there is no eofblocks tag (Sashiko).

Changes in v2:
 - Wait for direct I/O after taking the iolock (Christoph).
 - Clear the eofblocks tag only for preallocated and append-only files.

fstests generic/013 075 091 112 127 263 over pNFS (fsx without
copy_file_range) pass with NFSv4.1. With NFSv4.2, 075, 112 and 127 also
fail without this series. Commit 1066b688443b ("pnfs/blocklayout: don't
let a READ layout hide written extents") and, from the list,
"NFSv4/pNFS: prevent i_size regression while layoutcommit is
outstanding" fix them.

---
Daejun Park (4):
      xfs: wait for direct I/O in the pNFS layout operations
      xfs: split a helper out of xfs_free_eofblocks()
      xfs: handle cached and delalloc blocks past EOF in a pNFS LAYOUTCOMMIT
      xfs: punch delalloc blocks past EOF before mapping a pNFS layout

 fs/xfs/xfs_bmap_util.c |  32 ++++++++---
 fs/xfs/xfs_bmap_util.h |   1 +
 fs/xfs/xfs_pnfs.c      | 142 +++++++++++++++++++++++++++++++++++++++++++++++--
 3 files changed, 166 insertions(+), 9 deletions(-)
---
base-commit: 22d6f14a698a1c2d5cc96be523c466e928016272
change-id: 20261126-xfs-pnfs-delalloc-eof-75b3260aecbc

Best regards,
-- 
Daejun Park <daejun7.park@samsung.com>

