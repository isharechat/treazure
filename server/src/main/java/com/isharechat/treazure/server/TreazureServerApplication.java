package com.isharechat.treazure.server;

import com.isharechat.treazure.server.config.TreazureProperties;
import org.springframework.boot.SpringApplication;
import org.springframework.boot.autoconfigure.SpringBootApplication;
import org.springframework.boot.autoconfigure.security.servlet.UserDetailsServiceAutoConfiguration;
import org.springframework.boot.context.properties.EnableConfigurationProperties;
import org.springframework.scheduling.annotation.EnableScheduling;

@SpringBootApplication(exclude = UserDetailsServiceAutoConfiguration.class)
@EnableConfigurationProperties(TreazureProperties.class)
@EnableScheduling
public class TreazureServerApplication {

    public static void main(String[] args) {
        SpringApplication.run(TreazureServerApplication.class, args);
    }
}
