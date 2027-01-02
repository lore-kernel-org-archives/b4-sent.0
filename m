From: Joseph Morse <still_@mailum.com>
Date: Sat, 02 Jan 2027 04:51:14 -0500
Subject: [PATCH] selftests/mm: gup_longterm: fix VMA leak and mkstemp()
 error path
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270102-cat5-gup-longterm-l1-v1-1-9a1a2eb96ea8@mailum.com>
X-B4-Tracking: v=1; b=H4sIAJLIOGsC/x3MTQqAIBBA4avErBvQAennKtEibbKBstCKILp70
 vJbvPdA4iicoC0eiHxJki1k6LIANw/BM8qYDaSoUloRuuEw6M8dly34g+OKi0ZNtTPGuMZagpz
 ukSe5/23Xv+8HcDVuemYAAAA=
X-Change-ID: 20270102-cat5-gup-longterm-l1-128c555c9bb2
To: David Hildenbrand <david@kernel.org>, 
 John Hubbard <jhubbard@nvidia.com>, 
 Andrew Morton <akpm@linux-foundation.org>, 
 "Liam R. Howlett" <liam@infradead.org>, Vlastimil Babka <vbabka@kernel.org>, 
 Mike Rapoport <rppt@kernel.org>, Michal Hocko <mhocko@suse.com>, 
 Shuah Khan <shuah@kernel.org>
Cc: linux-mm@kvack.org, linux-kselftest@vger.kernel.org, 
 Joseph Morse <still_@mailum.com>
X-Mailer: b4 0.14.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798883477; l=1585;
 i=still_@mailum.com; h=from:subject:message-id;
 bh=Vx8etHmLkZI4U/giyfxRoQpgzyAl3EFVgfL6kg9STh4=;
 b=nkGIotv1Wy3GRCCzImN+vxjEHEp5L6HnXvhC5TgNvp57jujfylbuFvxsMI7U3rmIIrPLAIsO3
 tQSWUeRpbGOCuvXCHvme3q0C5rfs2RrEexpNLG4Z5TNQJwPYWhfJU8g
X-Developer-Key: i=still_@mailum.com; a=ed25519;
 pk=d7bcGc+qnTDxWd1aJoR3V3NFdLQI+2CPCFcfY0+641o=
X-Endpoint-Received: by B4 Relay for still_@mailum.com/default with auth_id=2077
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Break out of TEST_TYPE_IOURING instead of jumping straight to report
when skipping an unknown filesystem so mem gets unmapped, and skip
unlink() if mkstemp() fails to create the temporary file.

Signed-off-by: Joseph Morse <still_@mailum.com>
---
 tools/testing/selftests/mm/gup_longterm.c | 7 +++----
 1 file changed, 3 insertions(+), 4 deletions(-)

diff --git a/tools/testing/selftests/mm/gup_longterm.c b/tools/testing/selftests/mm/gup_longterm.c
index c9d8b44912638834e70cfaa0e4d46a4648701268..ec9e5e00c5382a9d9bcea1909f17db2fb13a13b1 100644
--- a/tools/testing/selftests/mm/gup_longterm.c
+++ b/tools/testing/selftests/mm/gup_longterm.c
@@ -235,7 +235,7 @@ static void do_test(int fd, size_t size, enum test_type type, bool shared)
 		if (shared && fs_is_unknown(fs_type)) {
 			ksft_print_msg("Unknown filesystem\n");
 			result = KSFT_SKIP;
-			goto report;
+			break;
 		}
 		should_work = !shared ||
 			      fs_supports_writable_longterm_pinning(fs_type);
@@ -348,10 +348,9 @@ static void run_with_local_tmpfile(test_fn fn, const char *desc)
 	log_test_start("%s ... with local tmpfile", desc);
 
 	fd = mkstemp(filename);
-	if (fd < 0)
+	if (fd < 0) {
 		ksft_print_msg("mkstemp() failed (%s)\n", strerror(errno));
-
-	if (unlink(filename)) {
+	} else if (unlink(filename)) {
 		ksft_print_msg("unlink() failed (%s)\n", strerror(errno));
 		close(fd);
 		fd = -1;

---
base-commit: 7fb701e686ca2395cb196a473617499557d0e56c
change-id: 20270102-cat5-gup-longterm-l1-128c555c9bb2

Abra cadabra,
-- 
Joseph Morse <still_@mailum.com>

