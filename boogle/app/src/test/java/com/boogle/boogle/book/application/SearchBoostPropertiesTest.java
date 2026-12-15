package com.boogle.boogle.book.application;

import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.boot.context.properties.bind.BindHandler;
import org.springframework.boot.context.properties.bind.Bindable;
import org.springframework.boot.context.properties.bind.Binder;
import org.springframework.boot.context.properties.bind.handler.NoUnboundElementsBindHandler;
import org.springframework.boot.context.properties.source.ConfigurationPropertySources;
import org.springframework.boot.env.YamlPropertySourceLoader;
import org.springframework.core.io.ClassPathResource;

import java.io.IOException;
import java.lang.reflect.Field;

import static org.assertj.core.api.Assertions.assertThat;

class SearchBoostPropertiesTest {

    @Test
    @DisplayName("application.yaml에 모든 가중치가 들어 있고, 모르는 설정 이름이 없다")
    void yaml_sets_every_boost() throws Exception {
        var sources = new YamlPropertySourceLoader().load("application", new ClassPathResource("application.yaml"));
        Binder binder = new Binder(ConfigurationPropertySources.from(sources));

        // 설정 이름에 오타가 있으면 예외가 난다
        SearchBoostProperties boost = binder
                .bind("search.boost", Bindable.of(SearchBoostProperties.class),
                        new NoUnboundElementsBindHandler(BindHandler.DEFAULT))
                .get();

        // 빠진 항목은 0으로 남아 검색 점수에서 조용히 사라지므로 막는다
        assertEverySet(boost);
        assertEverySet(boost.getSuggest());
    }

    private void assertEverySet(Object target) throws IllegalAccessException {
        for (Field field : target.getClass().getDeclaredFields()) {
            if (field.getType() != float.class) continue;
            field.setAccessible(true);
            assertThat(field.getFloat(target)).as(field.getName()).isPositive();
        }
    }
}
