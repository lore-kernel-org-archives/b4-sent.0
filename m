From: Ackerley Tng <ackerleytng@google.com>
Date: Sun, 13 Dec 2026 18:56:14 -0800
Subject: [PATCH RFC 13/21] selftests/mm: add unreserved allocation OOM
 HugeTLB test
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-hugetlb-accounting-v1-13-643564f4f9c6@google.com>
References: <20261213-hugetlb-accounting-v1-0-643564f4f9c6@google.com>
In-Reply-To: <20261213-hugetlb-accounting-v1-0-643564f4f9c6@google.com>
To: Andrew Morton <akpm@linux-foundation.org>, 
 David Hildenbrand <david@kernel.org>, 
 "Liam R. Howlett" <liam@infradead.org>, Vlastimil Babka <vbabka@kernel.org>, 
 Mike Rapoport <rppt@kernel.org>, Michal Hocko <mhocko@suse.com>, 
 Shuah Khan <shuah@kernel.org>, Muchun Song <muchun.song@linux.dev>, 
 Oscar Salvador <osalvador@suse.de>
Cc: linux-mm@kvack.org, linux-kselftest@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Aveline Noir <jm5905938@gmail.com>, 
 Chris Mason <mason@kernel.org>, David Carlier <devnexen@gmail.com>, 
 Gregory Price <gourry@gourry.net>, Hanxiang Xu <xuhx@hust.edu.cn>, 
 Hongfu Li <lihongfu@kylinos.cn>, Jianyue Wu <wujianyue000@gmail.com>, 
 Jinmeng Zhou <zhoujinmeng@bytedance.com>, 
 "Jose A. Perez de Azpillaga" <azpijr@gmail.com>, 
 Josef Bacik <josef@toxicpanda.com>, Joshua Hahn <joshua.hahnjy@gmail.com>, 
 Kaitao Cheng <kaitao.cheng@linux.dev>, 
 Karl Mehltretter <kmehltretter@gmail.com>, 
 Lance Yang <lance.yang@linux.dev>, Lisa Wang <wyihan@google.com>, 
 Usama Arif <usama.arif@linux.dev>, Wupeng Ma <mawupeng1@huawei.com>, 
 Zhao Li <enderaoelyther@gmail.com>, Ackerley Tng <ackerleytng@google.com>
X-Mailer: b4 0.17-dev
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797216969; l=2662;
 i=ackerleytng@google.com; s=20260225; h=from:subject:message-id;
 bh=jhOZ8DRLbkzbEJOPZhyjbptk+OGMRkns3E3h+yKmdec=;
 b=MmremjSuZf1oHWDmK7X4W5y2zJpUPnrE0xxd1a/RVc4+XTspdWct4SitZ3YWw0VkYpf1qOua4
 IvvuHE0fg+hBzb9BjjiM8UQ4QD9F7o4Gqyq/N9JyuBSlsUS71e0wAzG
X-Developer-Key: i=ackerleytng@google.com; a=ed25519;
 pk=sAZDYXdm6Iz8FHitpHeFlCMXwabodTm7p8/3/8xUxuU=
X-Endpoint-Received: by B4 Relay for ackerleytng@google.com/20260225 with auth_id=649
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Verify unreserved allocation ceiling enforcement and atomic failure
preservation across all five subpool variants.

Allocating up to the subpool or global ceiling and then attempting one
additional unreserved page must fail with no space left while leaving
all accounting counters unchanged.

Signed-off-by: Ackerley Tng <ackerleytng@google.com>
---
 .../testing/selftests/mm/hugetlb_accounting_test.c | 45 ++++++++++++++++++++++
 1 file changed, 45 insertions(+)

diff --git a/tools/testing/selftests/mm/hugetlb_accounting_test.c b/tools/testing/selftests/mm/hugetlb_accounting_test.c
index eeb4dac428d77..45ec8d4890c9a 100644
--- a/tools/testing/selftests/mm/hugetlb_accounting_test.c
+++ b/tools/testing/selftests/mm/hugetlb_accounting_test.c
@@ -617,4 +617,49 @@ TEST_F(accounting, unreserved_partial_free)
 	ASSERT_KERNEL_MATCHES_MODEL();
 }
 
+/*
+ * Test unreserved allocation ceiling enforcement and atomic failure
+ * preservation against both the subpool maximum ceiling and global
+ * availability.
+ */
+TEST_F(accounting, unreserved_alloc_oom)
+{
+	long limit = variant->max_hpages != -1 ?
+		     min(variant->max_hpages, TEST_NR_HUGEPAGES) :
+		     TEST_NR_HUGEPAGES;
+
+	ASSERT_EQ(kernel_mount_subpool(&self->ksys, variant->min_hpages,
+				       variant->max_hpages), 0);
+	ASSERT_EQ(action_create_subpool(&self->sys, variant->min_hpages,
+					variant->max_hpages), 0);
+	ASSERT_KERNEL_MATCHES_MODEL();
+
+	ASSERT_EQ(kernel_create_resv_map(&self->ksys), 0);
+	ASSERT_EQ(action_create_resv_map(&self->sys), 0);
+	ASSERT_KERNEL_MATCHES_MODEL();
+
+	/* Allocate up to the exact subpool or global ceiling. */
+	ASSERT_EQ(kernel_allocate_unreserved_pages(&self->ksys, limit), 0);
+	ASSERT_EQ(action_allocate_unreserved_pages(&self->sys, limit), 0);
+	ASSERT_KERNEL_MATCHES_MODEL();
+
+	/* Exceeding max_hpages or system_available by 1 fails atomically. */
+	ASSERT_EQ(kernel_allocate_unreserved_pages(&self->ksys, 1), -ENOSPC);
+	ASSERT_EQ(action_allocate_unreserved_pages(&self->sys, 1), -ENOSPC);
+	ASSERT_KERNEL_MATCHES_MODEL();
+
+	/* Free all allocated pages: subpool floor returns cleanly. */
+	ASSERT_EQ(kernel_free_pages(&self->ksys, limit), 0);
+	ASSERT_EQ(action_free_pages(&self->sys, limit), 0);
+	ASSERT_KERNEL_MATCHES_MODEL();
+
+	ASSERT_EQ(kernel_destroy_resv_map(&self->ksys), 0);
+	ASSERT_EQ(action_destroy_resv_map(&self->sys), 0);
+	ASSERT_KERNEL_MATCHES_MODEL();
+
+	ASSERT_EQ(kernel_umount_subpool(&self->ksys), 0);
+	ASSERT_EQ(action_remove_subpool(&self->sys), 0);
+	ASSERT_KERNEL_MATCHES_MODEL();
+}
+
 TEST_HARNESS_MAIN

-- 
2.56.1.987.g2ec0ab4260-goog

