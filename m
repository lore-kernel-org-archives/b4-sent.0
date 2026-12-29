From: David Zhuang <i@dz.ax>
Date: Mon, 28 Dec 2026 22:41:22 -0700
Subject: [PATCH 2/2] selftests/mm: test soft-dirty after moving a page
 table with mremap()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261228-mremap-softdirty-v1-2-3c73d5dfbedc@dz.ax>
References: <20261228-mremap-softdirty-v1-0-3c73d5dfbedc@dz.ax>
In-Reply-To: <20261228-mremap-softdirty-v1-0-3c73d5dfbedc@dz.ax>
To: David Hildenbrand <david@kernel.org>, 
 "Liam R. Howlett" <liam@infradead.org>, Vlastimil Babka <vbabka@kernel.org>, 
 Mike Rapoport <rppt@kernel.org>, Michal Hocko <mhocko@suse.com>, 
 Andrew Morton <akpm@linux-foundation.org>, Lorenzo Stoakes <ljs@kernel.org>, 
 Suren Baghdasaryan <surenb@google.com>, Pedro Falcato <pfalcato@suse.de>, 
 Shuah Khan <shuah@kernel.org>
Cc: linux-mm@kvack.org, linux-kselftest@vger.kernel.org, 
 David Zhuang <i@dz.ax>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798522884; l=3537; i=i@dz.ax;
 s=20261229; h=from:subject:message-id;
 bh=0PF7xJ+M/VdGU3haJk2iKlwKBp4zNY/0iWlfxQ0TRqQ=;
 b=UTgF/cx2I3DQDWG3J/Q0koQG0OehA/6MVPjOF0JjacWT/2Zhma5HZtmadHqDDZRKzj58usX/A
 4XhH/+CMWp/AU0dKB3vfLSrckPbsMtXnIA1bl1V8sr3PQDalOUyET45
X-Developer-Key: i=i@dz.ax; a=ed25519;
 pk=TtanTREq5cWOG+6e8sZXtulzH2BkVckrxTxQ7i9Wna4=
X-Endpoint-Received: by B4 Relay for i@dz.ax/20261229 with auth_id=2033
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Move one PMD worth of base pages to a PMD-aligned address, with and without
MREMAP_DONTUNMAP, and check that every moved page is reported as
soft-dirty. In both cases mremap() can move the page table as a whole.

Also move the same range to an address that is not PMD-aligned. That
forces mremap() to move the PTEs one by one and serves as a control.

Without the preceding fix, the two aligned cases fail with none of the
moved pages reported, and the control passes.

This test was written with the help of AI coding assistants (Claude Code
among them).

Signed-off-by: David Zhuang <i@dz.ax>
---
 tools/testing/selftests/mm/soft-dirty.c | 54 ++++++++++++++++++++++++++++++++-
 1 file changed, 53 insertions(+), 1 deletion(-)

diff --git a/tools/testing/selftests/mm/soft-dirty.c b/tools/testing/selftests/mm/soft-dirty.c
index f9fdf0298..0d3ee7c9e 100644
--- a/tools/testing/selftests/mm/soft-dirty.c
+++ b/tools/testing/selftests/mm/soft-dirty.c
@@ -312,6 +312,54 @@ static void test_merge(int pagemap_fd, int pagesize)
 	munmap(map, 2 * pagesize);
 }
 
+/*
+ * When source and destination are both PMD-aligned, mremap() can move a whole
+ * page table without walking its PTEs. The moved pages must still be reported
+ * soft-dirty, just like when the PTEs are moved one by one.
+ */
+static void test_mremap(int pagemap_fd, int pagesize, int flags, int offset,
+			const char *name)
+{
+	const size_t len = pmd_psize();
+	char *area, *src, *dst;
+	size_t i, nr_dirty = 0;
+
+	if (!len) {
+		ksft_test_result_skip("Test %s %s\n", __func__, name);
+		return;
+	}
+
+	/* Leave room to align src, and a gap between src and dst. */
+	area = mmap(NULL, 4 * len, PROT_READ | PROT_WRITE,
+		    MAP_ANON | MAP_PRIVATE, -1, 0);
+	if (area == MAP_FAILED)
+		ksft_exit_fail_msg("mmap failed\n");
+	src = (char *)(((uintptr_t)area + len - 1) & ~(len - 1));
+	dst = src + 2 * len + offset;
+
+	/* A PMD-mapped THP is moved differently, so use base pages. */
+	if (madvise(src, len, MADV_NOHUGEPAGE))
+		ksft_exit_fail_msg("madvise failed\n");
+	memset(src, 1, len);
+
+	/* This will clear VM_SOFTDIRTY too. */
+	clear_softdirty();
+
+	if (mremap(src, len, len, MREMAP_FIXED | MREMAP_MAYMOVE | flags,
+		   dst) == MAP_FAILED)
+		ksft_exit_fail_msg("mremap failed\n");
+
+	for (i = 0; i < len; i += pagesize)
+		nr_dirty += pagemap_is_softdirty(pagemap_fd, dst + i);
+
+	ksft_print_msg("%zu of %zu moved pages are soft-dirty\n",
+		       nr_dirty, len / pagesize);
+	ksft_test_result(nr_dirty == len / pagesize, "Test %s %s\n",
+			 __func__, name);
+
+	munmap(area, 4 * len);
+}
+
 static void test_mprotect_anon(int pagemap_fd, int pagesize)
 {
 	test_mprotect(pagemap_fd, pagesize, true);
@@ -332,7 +380,7 @@ int main(int argc, char **argv)
 	if (!softdirty_supported())
 		ksft_exit_skip("soft-dirty is not support\n");
 
-	ksft_set_plan(19);
+	ksft_set_plan(22);
 	pagemap_fd = open(PAGEMAP_FILE_PATH, O_RDONLY);
 	if (pagemap_fd < 0)
 		ksft_exit_fail_msg("Failed to open %s\n", PAGEMAP_FILE_PATH);
@@ -345,6 +393,10 @@ int main(int argc, char **argv)
 	test_mprotect_anon(pagemap_fd, pagesize);
 	test_mprotect_file(pagemap_fd, pagesize);
 	test_merge(pagemap_fd, pagesize);
+	test_mremap(pagemap_fd, pagesize, 0, 0, "PMD-aligned");
+	test_mremap(pagemap_fd, pagesize, MREMAP_DONTUNMAP, 0,
+		    "PMD-aligned, MREMAP_DONTUNMAP");
+	test_mremap(pagemap_fd, pagesize, 0, pagesize, "not PMD-aligned");
 
 	close(pagemap_fd);
 

-- 
2.47.3

