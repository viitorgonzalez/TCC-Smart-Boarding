package com.smartboarding.smartboarding_api;

import com.jayway.jsonpath.JsonPath;
import com.smartboarding.smartboarding_api.domain.list.entity.DailyList;
import com.smartboarding.smartboarding_api.domain.list.entity.ListStatus;
import com.smartboarding.smartboarding_api.domain.list.port.out.DailyListRepositoryPort;
import com.smartboarding.smartboarding_api.domain.route.port.out.RouteRepositoryPort;
import com.smartboarding.smartboarding_api.domain.user.entity.User;
import com.smartboarding.smartboarding_api.domain.user.port.out.UserRepositoryPort;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.testcontainers.service.connection.ServiceConnection;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.http.MediaType;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.test.context.TestPropertySource;
import org.springframework.test.context.bean.override.convention.TestBean;
import org.springframework.test.context.transaction.TestTransaction;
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
import java.util.List;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.jwt;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.patch;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/**
 * Banco com o seed de dev (mesmo {@code locations} do application-dev.properties).
 * Cada caso abaixo era um teste próprio; o teste único chama todos em sequência e
 * desfaz o banco entre um caso e outro ({@link #novoCaso()}), como acontecia com
 * um teste por método.
 *
 * <p><b>Perfis do seed:</b> os alunos de demonstração têm perfil completo para
 * entrar na lista (RN29), menos a Helena, que fica sem endereço de propósito para
 * mostrar o aviso de perfil incompleto (monografia 4.7.4).
 *
 * <p><b>Lista aberta pelo admin depois do horário</b> (monografia 4.7.1), reaberta
 * ou criada: a API diz ao app que ela aceita entrada ({@code acceptingEntries}) e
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
class DevSeedIT {

    private static final LocalDate SABADO = LocalDate.of(2026, 10, 17);
    private static final String INCOMPLETO_DE_PROPOSITO = "helena@student.com";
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
    @Autowired UserRepositoryPort userRepository;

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

    // Caso do teste doSeedDeDev().
    private void listaVencidaSemReaberturaRecusa() throws Exception {
        UUID id = listaVencida();

        mvc.perform(get("/api/lists/today").with(aluno()))
                .andExpect(jsonPath("$.data[0].acceptingEntries").value(false));
        mvc.perform(post("/api/lists/{id}/entries", id).with(aluno()))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.code").value("LIST_CLOSED"));
    }

    // Caso do teste doSeedDeDev().
    private void reaberturaDepoisDoHorarioPermiteEntrar() throws Exception {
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

    // Caso do teste doSeedDeDev().
    private void listaCriadaDepoisDoHorarioPermiteEntrar() throws Exception {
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

    // ── Perfis do seed.

    private List<User> alunos() {
        return userRepository.findAll().stream()
                .filter(u -> "STUDENT".equals(String.valueOf(u.getRole())))
                .toList();
    }

    private void alunosDoSeedTemPerfilCompletoMenosUm() {
        List<User> alunos = alunos();

        assertThat(alunos).hasSizeGreaterThan(1);
        assertThat(alunos)
                .filteredOn(u -> !u.getEmail().equals(INCOMPLETO_DE_PROPOSITO))
                .allSatisfy(u -> assertThat(u.missingForList())
                        .as("campos faltando de %s", u.getEmail())
                        .isEmpty());
    }

    private void helenaFicaSoSemEndereco() {
        User helena = userRepository.findByEmail(INCOMPLETO_DE_PROPOSITO).orElseThrow();

        assertThat(helena.missingForList()).containsExactly("address");
    }

    @Test
    void doSeedDeDev() throws Exception {
        alunosDoSeedTemPerfilCompletoMenosUm();
        novoCaso();
        helenaFicaSoSemEndereco();
        novoCaso();
        listaVencidaSemReaberturaRecusa();
        novoCaso();
        reaberturaDepoisDoHorarioPermiteEntrar();
        novoCaso();
        listaCriadaDepoisDoHorarioPermiteEntrar();
    }

    /** Desfaz o que o caso anterior gravou e abre transação nova, como num teste novo. */
    private void novoCaso() {
        TestTransaction.flagForRollback();
        TestTransaction.end();
        TestTransaction.start();
    }
}
