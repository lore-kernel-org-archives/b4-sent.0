From: Daejun Park <daejun7.park@samsung.com>
Date: Fri, 25 Dec 2026 09:18:18 +0900
Subject: [PATCH fstests 1/6] xfs/185: fix the device number checks
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261225-xfs-growfs-rt-test-v1-1-8a91d7182578@samsung.com>
References: <20261225-xfs-growfs-rt-test-v1-0-8a91d7182578@samsung.com>
In-Reply-To: <20261225-xfs-growfs-rt-test-v1-0-8a91d7182578@samsung.com>
To: Zorro Lang <zlang@kernel.org>, fstests@vger.kernel.org
Cc: linux-xfs@vger.kernel.org, "Darrick J. Wong" <djwong@kernel.org>, 
 Christoph Hellwig <hch@lst.de>, Dave Chinner <dgc@kernel.org>, 
 pdaejun@gmail.com, Daejun Park <daejun7.park@samsung.com>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798157897; l=1495;
 i=daejun7.park@samsung.com; s=20261006; h=from:subject:message-id;
 bh=I1NrxwZGxIzMaAZInazQxrLb+iVnQd6CWGnA1WIC6zI=;
 b=VGrzAbJHEkUJGShh/aL9sq+CkNg7HedUfSkVAiebz3BF+Be3i/lNmupQgz/sNsCYIuNcSVCnM
 syUSsWGDcp1BDczU+YCN5YZbimRNph/o5TUxozsGFdny71bl5+CHmBW
X-Developer-Key: i=daejun7.park@samsung.com; a=ed25519;
 pk=4yUfDqGRZTIj0Ik43z1GoMZRWCNm/rgX6uJuM9dtNIg=
X-Endpoint-Received: by B4 Relay for daejun7.park@samsung.com/20261006 with auth_id=1122
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

stat prints the device numbers in hex, but the fsmap command prints them
in decimal. The test fails if the minor number of the realtime loop
device is above 9.

The check of the minor numbers compares the major numbers by mistake.
Compare the minor numbers.

Signed-off-by: Daejun Park <daejun7.park@samsung.com>
---
 tests/xfs/185 | 12 ++++++------
 1 file changed, 6 insertions(+), 6 deletions(-)

diff --git a/tests/xfs/185 b/tests/xfs/185
index 84139be..a224e9f 100755
--- a/tests/xfs/185
+++ b/tests/xfs/185
@@ -52,15 +52,15 @@ test -z "$ddloop" && _fail "Could not create data loop device"
 test -z "$rtloop" && _fail "Could not create rt loop device"
 
 # dataloop must have a smaller device number than rtloop because fsmap sorts
-# the output by device number
-ddmajor=$(stat -c '%t' "$ddloop")
-rtmajor=$(stat -c '%t' "$rtloop")
+# the output by device number. stat prints the numbers in hex.
+ddmajor=$((0x$(stat -c '%t' "$ddloop")))
+rtmajor=$((0x$(stat -c '%t' "$rtloop")))
 test $ddmajor -le $rtmajor || \
 	_notrun "Data loopdev major $ddmajor larger than rt major $rtmajor"
 
-ddminor=$(stat -c '%T' "$ddloop")
-rtminor=$(stat -c '%T' "$rtloop")
-test $ddmajor -le $rtmajor || \
+ddminor=$((0x$(stat -c '%T' "$ddloop")))
+rtminor=$((0x$(stat -c '%T' "$rtloop")))
+test $ddminor -le $rtminor || \
 	_notrun "Data loopdev minor $ddminor larger than rt minor $rtminor"
 
 $MKFS_XFS_PROG -r rtdev=$rtloop $ddloop  >> $seqres.full

-- 
2.43.0

