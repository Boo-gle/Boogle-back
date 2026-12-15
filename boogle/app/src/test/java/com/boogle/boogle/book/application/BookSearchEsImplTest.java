package com.boogle.boogle.book.application;

import com.boogle.boogle.book.api.dto.BookSearchListResponse;
import com.boogle.boogle.book.api.dto.BookSearchRequest;
import com.boogle.boogle.book.domain.document.BookDocument;
import com.boogle.boogle.search.application.LowQualityKeywordDailyService;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.ArgumentCaptor;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.data.elasticsearch.client.elc.NativeQuery;
import org.springframework.data.elasticsearch.core.ElasticsearchOperations;
import org.springframework.data.elasticsearch.core.SearchHit;
import org.springframework.data.elasticsearch.core.SearchHits;
import org.springframework.data.elasticsearch.core.query.Query;

import java.util.List;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.lenient;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.times;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
class BookSearchEsImplTest {

    @Mock
    private ElasticsearchOperations elasticsearchOperations;

    @Mock
    private LowQualityKeywordDailyService lowQualityKeywordDailyService;

    private SearchBoostProperties boost;

    private BookSearchEsImpl bookSearchService;

    @BeforeEach
    void setUp() {
        boost = new SearchBoostProperties();
        bookSearchService = new BookSearchEsImpl(elasticsearchOperations, lowQualityKeywordDailyService, boost);
    }

    @Test
    @DisplayName("점수가 낮아도 일치하는 도서가 있으면 검색 결과와 전체 건수를 그대로 반환한다")
    void return_results_when_score_is_low() {
        SearchHits<BookDocument> found = searchHits(17914, 166.0F, hit("민음사 도서", 166.0F));
        stubSearch(found);

        BookSearchListResponse response = bookSearchService.search(request("민음사", "accuracy", 0));

        assertThat(response.totalCount()).isEqualTo(17914);
        assertThat(response.page().getContent()).extracting("title").containsExactly("민음사 도서");
        assertThat(response.page().getContent().get(0).score()).isEqualTo(166.0);
        verifySearchCount(1);
    }

    @Test
    @DisplayName("정확도순이 아니라 점수가 없어도 검색 결과를 반환한다")
    void return_results_when_score_is_not_calculated() {
        SearchHits<BookDocument> found = searchHits(102, Float.NaN, hit("자바 도서", Float.NaN));
        stubSearch(found);

        BookSearchListResponse response = bookSearchService.search(request("자바", "price_asc", 0));

        assertThat(response.totalCount()).isEqualTo(102);
        assertThat(response.page().getContent()).extracting("title").containsExactly("자바 도서");
        assertThat(response.page().getContent().get(0).score()).isNull();
        verifySearchCount(1);
    }

    @Test
    @DisplayName("일치하는 도서가 없으면 전체 건수 0과 함께 신간을 추천한다")
    void recommend_new_books_when_nothing_matches() {
        SearchHits<BookDocument> empty = searchHits(0, Float.NaN);
        SearchHits<BookDocument> newBooks = searchHits(30, Float.NaN, hit("신간", Float.NaN));
        when(elasticsearchOperations.search(any(Query.class), eq(BookDocument.class)))
                .thenReturn(empty, newBooks);

        BookSearchListResponse response = bookSearchService.search(request("없는검색어", "accuracy", 0));

        assertThat(response.totalCount()).isZero();
        assertThat(response.page().getContent()).extracting("title").containsExactly("신간");
        verifySearchCount(2);
    }

    @Test
    @DisplayName("마지막 페이지를 넘어가면 추천 도서 대신 빈 목록과 실제 건수를 반환한다")
    void return_empty_page_when_page_is_out_of_range() {
        SearchHits<BookDocument> outOfRange = searchHits(5, 1192.0F);
        stubSearch(outOfRange);

        BookSearchListResponse response = bookSearchService.search(request("리액트", "accuracy", 10));

        assertThat(response.totalCount()).isEqualTo(5);
        assertThat(response.page().getContent()).isEmpty();
        verifySearchCount(1);
    }

    @Test
    @DisplayName("설정한 가중치가 검색 쿼리에 들어간다")
    void search_query_uses_configured_boost() {
        boost.setTitleExact(7.0F);
        boost.setAuthorMatch(0.5F);
        stubSearch(searchHits(1, 1.0F, hit("자바 도서", 1.0F)));

        bookSearchService.search(request("자바", "accuracy", 0));

        List<co.elastic.clients.elasticsearch._types.query_dsl.Query> should = capturedQuery().bool().should();
        assertThat(should).anySatisfy(q -> {
            assertThat(q.isTerm()).isTrue();
            assertThat(q.term().field()).isEqualTo("title.keyword");
            assertThat(q.term().boost()).isEqualTo(7.0F);
        });
        assertThat(should).anySatisfy(q -> {
            assertThat(q.isMatch()).isTrue();
            assertThat(q.match().field()).isEqualTo("author");
            assertThat(q.match().boost()).isEqualTo(0.5F);
        });
    }

    @Test
    @DisplayName("설정한 가중치가 자동완성 쿼리에 들어간다")
    void suggestion_query_uses_configured_boost() {
        boost.getSuggest().setTitlePrefix(4.5F);
        boost.getSuggest().setAuthorPrefix(2.0F);
        stubSearch(searchHits(0, Float.NaN));

        bookSearchService.getSuggestions("자바");

        assertThat(capturedQuery().bool().must().get(0).multiMatch().fields())
                .containsExactly("title.suggest^4.5", "author^2");
    }

    private co.elastic.clients.elasticsearch._types.query_dsl.Query capturedQuery() {
        ArgumentCaptor<Query> captor = ArgumentCaptor.forClass(Query.class);
        verify(elasticsearchOperations).search(captor.capture(), eq(BookDocument.class));
        return ((NativeQuery) captor.getValue()).getQuery();
    }

    private void stubSearch(SearchHits<BookDocument> hits) {
        when(elasticsearchOperations.search(any(Query.class), eq(BookDocument.class))).thenReturn(hits);
    }

    private void verifySearchCount(int count) {
        verify(elasticsearchOperations, times(count)).search(any(Query.class), eq(BookDocument.class));
    }

    private BookSearchRequest request(String keyword, String sort, int page) {
        return new BookSearchRequest(keyword, null, null, null, null, null, null, page, 15, sort);
    }

    @SafeVarargs
    @SuppressWarnings("unchecked")
    private SearchHits<BookDocument> searchHits(long total, float maxScore, SearchHit<BookDocument>... hits) {
        SearchHits<BookDocument> searchHits = mock(SearchHits.class);
        lenient().when(searchHits.getTotalHits()).thenReturn(total);
        lenient().when(searchHits.getMaxScore()).thenReturn(maxScore);
        lenient().when(searchHits.getSearchHits()).thenReturn(List.of(hits));
        return searchHits;
    }

    @SuppressWarnings("unchecked")
    private SearchHit<BookDocument> hit(String title, float score) {
        SearchHit<BookDocument> hit = mock(SearchHit.class);
        lenient().when(hit.getContent()).thenReturn(BookDocument.builder().id("1").title(title).build());
        lenient().when(hit.getScore()).thenReturn(score);
        return hit;
    }
}
