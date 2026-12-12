package com.isharechat.treazure.server.config;

import com.isharechat.treazure.server.sync.SyncHeaderInterceptor;
import org.springframework.context.annotation.Configuration;
import org.springframework.web.servlet.config.annotation.InterceptorRegistry;
import org.springframework.web.servlet.config.annotation.WebMvcConfigurer;

@Configuration
public class WebMvcConfig implements WebMvcConfigurer {

    private final SyncHeaderInterceptor syncHeaderInterceptor;

    public WebMvcConfig(SyncHeaderInterceptor syncHeaderInterceptor) {
        this.syncHeaderInterceptor = syncHeaderInterceptor;
    }

    @Override
    public void addInterceptors(InterceptorRegistry registry) {
        registry.addInterceptor(syncHeaderInterceptor).addPathPatterns("/api/v1/books/*/sync/**");
    }
}
