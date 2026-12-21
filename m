From: Peder Bergan <peder.bergan@gmail.com>
Date: Mon, 21 Dec 2026 12:04:33 +0100
Subject: [PATCH] fs/select: iterate over set bits in do_select()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-submit-select-set-bits-v1-1-429c69969763@gmail.com>
X-B4-Tracking: v=1; b=H4sIAMAHKWsC/yWM2wrCMBBEf6Xss4smVC3+ivQhl41dMbFkYxFK/
 72JPg1nmDMrCGUmgVu3QqaFhd+pgjp04CaTHoTsK4M+6YvSWqF8bOSCQi9yLQpaLoI+eHMden0
 eyEOV50yBv7/j+/jnaj6r097awhohtNkkN7Wq4XEJgjHiTDnAtu1puwR3nQAAAA==
X-Change-ID: 20261221-submit-select-set-bits-dfda784258ed
To: Alexander Viro <viro@zeniv.linux.org.uk>, 
 Christian Brauner <brauner@kernel.org>
Cc: Jan Kara <jack@suse.cz>, linux-fsdevel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797851081; l=2893;
 i=peder.bergan@gmail.com; s=kernel-contributions; h=from:subject:message-id;
 bh=R3+OOcV1Zw7egUMzxYDPZ3JwG+cOgLUHKh9s5abP5AQ=;
 b=/D5vY2jhZGNy//GJKRL++RM9h0Cm4qQx95xt3wVsmBlH8uAK7BeArNGrrG2j0nLc+HKYn2rVs
 vgypgkVU9lKCaMe9s4M/3gVkprFHwd3+3Uj0tVCd4Ojqlm0kS+1jBmu
X-Developer-Key: i=peder.bergan@gmail.com; a=ed25519;
 pk=39790pn1YZCulHBoUG1uiQI1Hm01EvhBEa2zVrS/yN0=
X-Endpoint-Received: by B4 Relay for peder.bergan@gmail.com/kernel-contributions with auth_id=1395
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

do_select() skips empty words, but scans a nonempty word one bit at
a time. With only fd 63 set on a 64-bit machine, it tests 63 unused
bits before polling the file.

Use __ffs() to find the next descriptor in the union of the three
input masks and clear the lowest set bit on each iteration. This
keeps the polling order and leaves the individual masks intact for
counting events. Keep the nfds check since the last word can have
bits set beyond the requested range.

I measured select() in a single-vCPU x86-64 KVM guest pinned to a
Ryzen 7 9800X3D, using GCC 16.2.1. These are median times in ns per
operation across 24 pairs of boots, alternating the boot order.

                                      Before     After
  16 pipes, one ready                    558       358
  Pipe round trip                       2971      2789
  1021 ready descriptors               12735     12610

The pipes use fds 63, 127, ..., 1023, one at the end of each word.
The first test uses a zero timeout. The round trip includes sending
a byte to a child, waiting in select() on the same set of pipes and
reading the reply. The dense test uses a zero timeout and fds 3
through 1023 duplicated from one readable eventfd.

Signed-off-by: Peder Bergan <peder.bergan@gmail.com>
---
 fs/select.c | 20 ++++++++++----------
 1 file changed, 10 insertions(+), 10 deletions(-)

diff --git a/fs/select.c b/fs/select.c
index 95d76531015aa7..89b80b22289fc6 100644
--- a/fs/select.c
+++ b/fs/select.c
@@ -516,24 +516,24 @@ static noinline_for_stack int do_select(int n, fd_set_bits *fds, struct timespec
 		inp = fds->in; outp = fds->out; exp = fds->ex;
 		rinp = fds->res_in; routp = fds->res_out; rexp = fds->res_ex;
 
-		for (i = 0; i < n; ++rinp, ++routp, ++rexp) {
-			unsigned long in, out, ex, all_bits, bit = 1, j;
+		for (i = 0; i < n; i += BITS_PER_LONG, ++rinp, ++routp, ++rexp) {
+			unsigned long in, out, ex, all_bits;
 			unsigned long res_in = 0, res_out = 0, res_ex = 0;
 			__poll_t mask;
 
 			in = *inp++; out = *outp++; ex = *exp++;
 			all_bits = in | out | ex;
-			if (all_bits == 0) {
-				i += BITS_PER_LONG;
+			if (!all_bits)
 				continue;
-			}
 
-			for (j = 0; j < BITS_PER_LONG; ++j, ++i, bit <<= 1) {
-				if (i >= n)
+			while (all_bits) {
+				unsigned int fd = i + __ffs(all_bits);
+				unsigned long bit = all_bits & -all_bits;
+
+				if (fd >= n)
 					break;
-				if (!(bit & all_bits))
-					continue;
-				mask = select_poll_one(i, wait, in, out, bit,
+				all_bits &= all_bits - 1;
+				mask = select_poll_one(fd, wait, in, out, bit,
 						       busy_flag);
 				if ((mask & POLLIN_SET) && (in & bit)) {
 					res_in |= bit;

---
base-commit: a7074f67f842e58e67310f62c9c6cf7f575798ec
change-id: 20261221-submit-select-set-bits-dfda784258ed

Best regards,
--  
Peder Bergan <peder.bergan@gmail.com>

