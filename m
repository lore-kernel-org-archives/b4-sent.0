From: Ackerley Tng <ackerleytng@google.com>
Date: Sun, 13 Dec 2026 18:56:20 -0800
Subject: [PATCH RFC 19/21] selftests/mm: add pinned unallocate-to-reserve
 HugeTLB test
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-hugetlb-accounting-v1-19-643564f4f9c6@google.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797216969; l=3010;
 i=ackerleytng@google.com; s=20260225; h=from:subject:message-id;
 bh=0UroIQcp7ykQ5nVnKDW4G0CTf+ZIGa9G3/O907rdzI0=;
 b=n6f1ZPZaYUvpnm0kK9y39h9sSvC0HDuz6cm3OOietb3x/BAT4yTLOeEd+c6d2nshr+JEIro1+
 HH2A6rt51BsCgooTFAh+8tFsNihXKqvTqYdVbrpzLjV8kwKY/MnWiEB
X-Developer-Key: i=ackerleytng@google.com; a=ed25519;
 pk=sAZDYXdm6Iz8FHitpHeFlCMXwabodTm7p8/3/8xUxuU=
X-Endpoint-Received: by B4 Relay for ackerleytng@google.com/20260225 with auth_id=649
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add a test across all five subpool variants verifying that
unallocating a pinned private folio does not restore a reservation
into the mapping while the physical hugepage remains in use.

Releasing the detached pin before unmounting isolates the
reservation underflow when the mapping is torn down and the folio is
later unpinned.

Suggested-by: David Hildenbrand (Arm) <david@kernel.org>
Signed-off-by: Ackerley Tng <ackerleytng@google.com>
Link: https://lore.kernel.org/all/20261116-fixes_hugetlb-v2-14-4dd9e94ea9ac@kernel.org/
---
 .../testing/selftests/mm/hugetlb_accounting_test.c | 47 ++++++++++++++++++++++
 1 file changed, 47 insertions(+)

diff --git a/tools/testing/selftests/mm/hugetlb_accounting_test.c b/tools/testing/selftests/mm/hugetlb_accounting_test.c
index c32bdef856419..0328040680c13 100644
--- a/tools/testing/selftests/mm/hugetlb_accounting_test.c
+++ b/tools/testing/selftests/mm/hugetlb_accounting_test.c
@@ -906,4 +906,51 @@ TEST_F(accounting, unallocate_to_reserve)
 	ASSERT_KERNEL_MATCHES_MODEL();
 }
 
+/*
+ * Test unallocating a pinned private folio. Unallocating a pinned folio
+ * must not restore a reservation because the physical folio remains in use
+ * until the pin is dropped.
+ */
+TEST_F(accounting, unallocate_to_reserve_pinned)
+{
+	ASSERT_EQ(kernel_mount_subpool(&self->ksys, variant->min_hpages,
+				       variant->max_hpages), 0);
+	ASSERT_EQ(action_create_subpool(&self->sys, variant->min_hpages,
+					variant->max_hpages), 0);
+	ASSERT_KERNEL_MATCHES_MODEL();
+
+	ASSERT_EQ(kernel_create_resv_map_private(&self->ksys), 0);
+	ASSERT_EQ(action_create_resv_map_private(&self->sys), 0);
+	ASSERT_KERNEL_MATCHES_MODEL();
+
+	ASSERT_EQ(kernel_reserve_pages(&self->ksys, 1), 0);
+	ASSERT_EQ(action_reserve_pages(&self->sys, 1), 0);
+	ASSERT_KERNEL_MATCHES_MODEL();
+	ASSERT_EQ(kernel_allocate_reserved_pages(&self->ksys, 1), 0);
+	ASSERT_EQ(action_allocate_reserved_pages(&self->sys, 1), 0);
+	ASSERT_KERNEL_MATCHES_MODEL();
+	ASSERT_EQ(kernel_pin_pages(&self->ksys, 1), 0);
+	ASSERT_EQ(action_pin_pages(&self->sys, 1), 0);
+	ASSERT_KERNEL_MATCHES_MODEL();
+
+	/* Pinned unallocate-to-reserve must not restore reservation. */
+	ASSERT_EQ(kernel_unallocate_to_reserve(&self->ksys, 1), 0);
+	ASSERT_EQ(action_unallocate_to_reserve(&self->sys, 1), 0);
+	ASSERT_KERNEL_MATCHES_MODEL();
+
+	/* Closing VMA detaches the pinned folio. */
+	ASSERT_EQ(kernel_destroy_resv_map(&self->ksys), 0);
+	ASSERT_EQ(action_destroy_resv_map(&self->sys), 0);
+	ASSERT_KERNEL_MATCHES_MODEL();
+
+	/* Releasing the detached pin before unmount isolates underflow. */
+	ASSERT_EQ(kernel_unpin_detached_pages(&self->ksys, 1), 0);
+	ASSERT_EQ(action_unpin_detached_pages(&self->sys, 1), 0);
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

