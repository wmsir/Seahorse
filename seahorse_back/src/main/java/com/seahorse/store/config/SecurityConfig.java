package com.seahorse.store.config;

import com.seahorse.store.context.JwtAuthFilter;
import jakarta.servlet.FilterChain;
import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import lombok.RequiredArgsConstructor;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpMethod;
import org.springframework.security.config.annotation.method.configuration.EnableMethodSecurity;
import org.springframework.security.config.annotation.web.builders.HttpSecurity;
import org.springframework.security.config.annotation.web.configuration.EnableWebSecurity;
import org.springframework.security.config.annotation.web.configurers.AbstractHttpConfigurer;
import org.springframework.security.config.http.SessionCreationPolicy;
import org.springframework.security.crypto.bcrypt.BCryptPasswordEncoder;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.security.web.SecurityFilterChain;
import org.springframework.security.web.authentication.UsernamePasswordAuthenticationFilter;
import org.springframework.web.cors.CorsConfiguration;
import org.springframework.web.cors.CorsConfigurationSource;
import org.springframework.web.cors.UrlBasedCorsConfigurationSource;
import org.springframework.web.filter.CorsFilter;
import org.springframework.web.filter.OncePerRequestFilter;

import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.util.Arrays;

@Configuration
@EnableWebSecurity
@EnableMethodSecurity
@RequiredArgsConstructor
public class SecurityConfig {

    private final JwtAuthFilter jwtAuthFilter;

    @Bean
    public PasswordEncoder passwordEncoder() {
        return new BCryptPasswordEncoder();
    }

    @Bean
    public SecurityFilterChain filterChain(HttpSecurity http) throws Exception {
        http
            .csrf(AbstractHttpConfigurer::disable)
            .cors(cors -> cors.configurationSource(corsConfigurationSource()))
            .sessionManagement(session -> session.sessionCreationPolicy(SessionCreationPolicy.STATELESS))
            .exceptionHandling(ex -> ex
                .authenticationEntryPoint((req, resp, authEx) -> {
                    resp.setStatus(HttpServletResponse.SC_UNAUTHORIZED);
                    resp.setCharacterEncoding(StandardCharsets.UTF_8.name());
                    resp.setContentType("application/json;charset=UTF-8");
                    resp.getWriter().write("{\"code\":401,\"message\":\"未登录或登录凭证已过期，请重新登录\",\"data\":null,\"timestamp\":" + System.currentTimeMillis() + "}");
                })
                .accessDeniedHandler((req, resp, deniedEx) -> {
                    resp.setStatus(HttpServletResponse.SC_FORBIDDEN);
                    resp.setCharacterEncoding(StandardCharsets.UTF_8.name());
                    resp.setContentType("application/json;charset=UTF-8");
                    resp.getWriter().write("{\"code\":403,\"message\":\"权限不足，无权执行该受限操作\",\"data\":null,\"timestamp\":" + System.currentTimeMillis() + "}");
                })
            )
            .authorizeHttpRequests(auth -> auth
                .requestMatchers(HttpMethod.OPTIONS, "/**").permitAll()
                // 1. 网关健康检查与公共探测端点（生产关闭匿名 API 文档暴露）
                .requestMatchers(
                    "/api",
                    "/api/",
                    "/api/health",
                    "/api/ping",
                    "/favicon.ico",
                    "/error"
                ).permitAll()
                // 2. 认证、自助注册、找回密码与小程序免登端点
                .requestMatchers(
                    "/api/auth/login",
                    "/api/auth/oneid-exchange",
                    "/api/auth/member-login",
                    "/api/auth/member-send-code",
                    "/api/auth/register-merchant",
                    "/api/auth/plans",
                    "/api/auth/send-reset-code",
                    "/api/auth/reset-password",
                    "/api/miniapp/auth/**"
                ).permitAll()
                // 3. H5/扫码点单/自助开卡/门店基础公开只读端点（移除会员PII检索/预约/会话流水匿名访问）
                .requestMatchers(HttpMethod.GET,
                    "/api/store/info",
                    "/api/store/register-config",
                    "/api/store/common-remarks",
                    "/api/store/staff-display-mode",
                    "/api/store/notice/list",
                    "/api/store/notice/urgent-latest",
                    "/api/space/public/**",
                    "/api/space/list",
                    "/api/product/list",
                    "/api/product/categories",
                    "/api/card-template/list",
                    "/api/industry/**",
                    "/api/member/levels/rules"
                ).permitAll()
                // 4. H5/扫码点单/自助开卡/招聘/入职公开提交端点
                .requestMatchers(HttpMethod.POST,
                    "/api/member/register",
                    "/api/space/call-service",
                    "/api/space/order-notify",
                    "/api/space/qr-order",
                    "/api/merchant/staff/self-register",
                    "/api/job-application/submit",
                    "/api/appointment/create"
                ).permitAll()
                // 5. 平台开发商运营后台仅限平台超级管理员角色访问
                .requestMatchers("/api/vendor/**").hasAuthority("ROLE_PLATFORM_DEVELOPER")
                // 6. 门店内部业务运营接口禁止 CUSTOMER_MEMBER 顾客角色越权访问
                .requestMatchers(
                    "/api/billing/**",
                    "/api/session/**",
                    "/api/dashboard/**",
                    "/api/merchant/**",
                    "/api/appointment/**",
                    "/api/attendance/**",
                    "/api/leave/**",
                    "/api/audit/**",
                    "/api/config/**",
                    "/api/notification/**",
                    "/api/tenant/**"
                ).hasAnyAuthority(
                    "ROLE_PLATFORM_DEVELOPER",
                    "ROLE_SUPER_ADMIN",
                    "ROLE_STORE_MANAGER",
                    "ROLE_TENANT_ADMIN",
                    "ROLE_STORE_OWNER",
                    "ROLE_MERCHANT_ADMIN",
                    "ROLE_CASHIER",
                    "ROLE_TECHNICIAN",
                    "ROLE_WAITER"
                )
                // 7. 其余接口（含 /api/member-portal/**、/api/auth/me 等）必须携带有效 JWT 令牌
                .anyRequest().authenticated()
            )
            .headers(headers -> headers.frameOptions(frame -> frame.sameOrigin()))
            .addFilterAfter(trustedSameOriginCorsEchoFilter(corsConfigurationSource()), CorsFilter.class)
            .addFilterBefore(jwtAuthFilter, UsernamePasswordAuthenticationFilter.class);

        return http.build();
    }

    /**
     * 启用 forward-headers-strategy=native 后，https://fwpt.cn 同源 POST 请求会被 Spring CorsFilter
     * 识别为同源请求而省略 Access-Control-Allow-Origin；此处仅对白名单内且尚未写入 ACAO 的同源请求补齐
     * 响应头，非白名单跨域来源仍由前置 CorsFilter 直接以 403 拦截。
     */
    private OncePerRequestFilter trustedSameOriginCorsEchoFilter(CorsConfigurationSource corsSource) {
        return new OncePerRequestFilter() {
            @Override
            protected void doFilterInternal(HttpServletRequest request, HttpServletResponse response, FilterChain filterChain)
                    throws ServletException, IOException {
                String origin = request.getHeader(HttpHeaders.ORIGIN);
                if (origin != null && !origin.isBlank() && response.getHeader(HttpHeaders.ACCESS_CONTROL_ALLOW_ORIGIN) == null) {
                    CorsConfiguration config = corsSource.getCorsConfiguration(request);
                    if (config != null) {
                        String allowed = config.checkOrigin(origin);
                        if (allowed != null) {
                            response.setHeader(HttpHeaders.ACCESS_CONTROL_ALLOW_ORIGIN, allowed);
                            if (Boolean.TRUE.equals(config.getAllowCredentials())) {
                                response.setHeader(HttpHeaders.ACCESS_CONTROL_ALLOW_CREDENTIALS, "true");
                            }
                            if (config.getExposedHeaders() != null && !config.getExposedHeaders().isEmpty()) {
                                response.setHeader(HttpHeaders.ACCESS_CONTROL_EXPOSE_HEADERS,
                                        String.join(", ", config.getExposedHeaders()));
                            }
                        }
                    }
                }
                filterChain.doFilter(request, response);
            }
        };
    }

    @Bean
    public CorsConfigurationSource corsConfigurationSource() {
        CorsConfiguration configuration = new CorsConfiguration();
        configuration.setAllowedOriginPatterns(Arrays.asList(
            "https://fwpt.cn",
            "https://*.fwpt.cn",
            "http://localhost:*",
            "http://127.0.0.1:*",
            "tauri://localhost",
            "http://tauri.localhost",
            "https://tauri.localhost"
        ));
        configuration.setAllowedMethods(Arrays.asList("GET", "POST", "PUT", "DELETE", "OPTIONS", "PATCH"));
        configuration.setAllowedHeaders(Arrays.asList(
            "Authorization",
            "Content-Type",
            "X-Requested-With",
            "Accept",
            "Origin",
            "Access-Control-Request-Method",
            "Access-Control-Request-Headers",
            "X-Tenant-Id",
            "X-Store-Id",
            "X-User-Name",
            "X-Silent-Error",
            "X-Client-Platform",
            "X-Device-Type",
            "X-Device-Model"
        ));
        configuration.setExposedHeaders(Arrays.asList("Authorization"));
        configuration.setAllowCredentials(true);
        configuration.setMaxAge(3600L);

        UrlBasedCorsConfigurationSource source = new UrlBasedCorsConfigurationSource();
        source.registerCorsConfiguration("/**", configuration);
        return source;
    }
}
