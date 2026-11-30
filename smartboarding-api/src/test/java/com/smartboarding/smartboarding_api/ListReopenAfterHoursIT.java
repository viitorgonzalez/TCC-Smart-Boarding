package com.smartboarding.smartboarding_api;

import com.jayway.jsonpath.JsonPath;
import com.smartboarding.smartboarding_api.domain.list.entity.DailyList;
import com.smartboarding.smartboarding_api.domain.list.entity.ListStatus;
import com.smartboarding.smartboarding_api.domain.list.port.out.DailyListRepositoryPort;
import com.smartboarding.smartboarding_api.domain.route.port.out.RouteRepositoryPort;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.testcontainers.service.connection.ServiceConnection;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.http.MediaType;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.test.context.TestPropertySource;
import org.springframework.test.context.bean.override.convention.TestBean;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.request.RequestPostProcessor;
import org.springframework.transaction.annotation.Transactional;
import org.testcontainers.containers.PostgreSQLContainer;
import org.testcontainers.junit.jupiter.Container;
import org.testcontainers.junit.jupiter.Testcontainers;

import java.time.Clock;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneId;
import java.util.UUID;

import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.jwt;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.patch;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/**
 * Lista aberta pelo admin depois do horário (monografia 4.7.1), reaberta ou
 * criada: a API diz ao app que ela aceita entrada ({@code acceptingEntries}) e
 * aceita de fato a inscrição. Sem a ação do admin, a lista vencida recusa.
 *
 * <p>O relógio fica num <b>sábado</b> às 17:00 (fechamento do seed: 16:00): no
 * fim de semana a varredura de abertura não cria lista sozinha, e o teste é
 * {@code @Transactional}, então a de fechamento (outra thread) não enxerga as
 * listas daqui. Nenhuma das duas regras testadas depende do dia da semana.
 */
@Testcontainers
@SpringBootTest
@AutoConfigureMockMvc
@Transactional
@TestPropertySource(properties = "spring.flyway.locations=classpath:db/migration,classpath:db/seed")
class ListReopenAfterHoursIT {

    private static final LocalDate SABADO = LocalDate.of(2026, 10, 17);
    private static final UUID ROTA = UUID.fromString("aaaaaaaa-0000-0000-0000-000000000001");

    @Container
    @ServiceConnection
    static final PostgreSQLContainer<?> postgres = new PostgreSQLContainer<>("postgres:16");

    @TestBean
    Clock clock;

    static Clock clock() {
        return Clock.fixed(Instant.parse("2026-10-17T20:00:00Z"), ZoneId.of("America/Sao_Paulo"));
    }

    @Autowired MockMvc mvc;
    @Autowired DailyListRepositoryPort dailyListRepository;
    @Autowired RouteRepositoryPort routeRepository;

    private static RequestPostProcessor as(String id, String email, String role) {
        return jwt().jwt(b -> b.subject(email).claim("scope", role).claim("uid", id))
                .authorities(new SimpleGrantedAuthority("ROLE_" + role));
    }

    private static RequestPostProcessor aluno() {
        return as("aaaaaaaa-0000-0000-0000-000000000201", "vitor@student.com", "STUDENT");
    }

    private static RequestPostProcessor admin() {
        return as("aaaaaaaa-0000-0000-0000-000000000101", "admin@smartboarding.com", "ADMIN");
    }

    /** Lista do dia aberta pela varredura e não mexida pelo admin, já passada do horário. */
    private UUID listaVencida() {
        return dailyListRepository.save(DailyList.builder()
                .route(routeRepository.findById(ROTA).orElseThrow())
                .date(SABADO).status(ListStatus.OPEN).build()).getId();
    }

    private String listaDeHojeDoAluno() throws Exception {
        return mvc.perform(get("/api/lists/today").with(aluno()))
                .andExpect(status().isOk())
                .andReturn().getResponse().getContentAsString();
    }

    @Test
    void listaVencidaSemReaberturaRecusa() throws Exception {
        UUID id = listaVencida();

        mvc.perform(get("/api/lists/today").with(aluno()))
                .andExpect(jsonPath("$.data[0].acceptingEntries").value(false));
        mvc.perform(post("/api/lists/{id}/entries", id).with(aluno()))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.code").value("LIST_CLOSED"));
    }

    @Test
    void reaberturaDepoisDoHorarioPermiteEntrar() throws Exception {
        UUID id = listaVencida();

        mvc.perform(patch("/api/lists/{id}", id).with(admin())
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"status":"OPEN","reason":"Ônibus extra liberado"}"""))
                .andExpect(status().isOk());

        mvc.perform(get("/api/lists/today").with(aluno()))
                .andExpect(jsonPath("$.data[0].acceptingEntries").value(true));
        mvc.perform(post("/api/lists/{id}/entries", id).with(aluno()))
                .andExpect(status().isCreated());
    }

    @Test
    void listaCriadaDepoisDoHorarioPermiteEntrar() throws Exception {
        mvc.perform(post("/api/lists").with(admin())
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"routeId":"%s","date":"%s","reason":"Aula extra no sábado"}"""
                                .formatted(ROTA, SABADO)))
                .andExpect(status().is2xxSuccessful());

        String hoje = listaDeHojeDoAluno();
        String id = JsonPath.read(hoje, "$.data[0].id");
        mvc.perform(get("/api/lists/today").with(aluno()))
                .andExpect(jsonPath("$.data[0].acceptingEntries").value(true));
        mvc.perform(post("/api/lists/{id}/entries", id).with(aluno()))
                .andExpect(status().isCreated());
    }
}
