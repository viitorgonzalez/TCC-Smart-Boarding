package com.smartboarding.smartboarding_api;

import com.smartboarding.smartboarding_api.domain.list.entity.DailyList;
import com.smartboarding.smartboarding_api.domain.list.port.out.DailyListRepositoryPort;
import com.smartboarding.smartboarding_api.domain.notification.port.in.ListNotificationsUseCase;
import com.smartboarding.smartboarding_api.domain.notification.port.in.PublishNotificationUseCase;
import com.smartboarding.smartboarding_api.domain.notification.port.in.RegisterDeviceTokenUseCase;
import com.smartboarding.smartboarding_api.domain.notification.port.in.RemoveDeviceTokenUseCase;
import com.smartboarding.smartboarding_api.domain.notification.port.out.DeviceTokenRepositoryPort;
import com.smartboarding.smartboarding_api.domain.notification.port.out.FcmPort;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.mockito.ArgumentCaptor;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.testcontainers.service.connection.ServiceConnection;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.TestPropertySource;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.context.bean.override.mockito.MockitoSpyBean;
import com.smartboarding.smartboarding_api.infrastructure.persistence.notification.DeviceTokenJpaRepository;
import org.testcontainers.containers.PostgreSQLContainer;
import org.testcontainers.junit.jupiter.Container;
import org.testcontainers.junit.jupiter.Testcontainers;

import java.util.List;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.atLeastOnce;
import static org.mockito.Mockito.verify;

/**
 * Destinatários do push contra o banco de verdade (consultas nativas com JOIN).
 *
 * <p>Tabela 4.12 (UC09): o aviso de uma rota "não chega aos alunos das demais
 * rotas". UC do trajeto: "os alunos inscritos recebem uma notificação a cada
 * ação". Sem {@code @Transactional}: o {@code publishForList} abre transação
 * própria e não enxergaria dados não confirmados. O container é só desta classe.
 */
@Testcontainers
@SpringBootTest
@TestPropertySource(properties = "spring.flyway.locations=classpath:db/migration,classpath:db/seed")
class PushAudienceIT {

    private static final UUID ROTA = UUID.fromString("aaaaaaaa-0000-0000-0000-000000000001");
    private static final UUID OUTRA_ROTA = UUID.fromString("aaaaaaaa-0000-0000-0000-0000000000f2");
    private static final UUID LISTA_DO_DIA = UUID.fromString("aaaaaaaa-0000-0000-0000-000000000301");
    private static final String INSCRITO = "aaaaaaaa-0000-0000-0000-000000000201";  // vitor, na lista
    private static final String MEMBRO = "aaaaaaaa-0000-0000-0000-000000000207";    // fernanda, fora da lista
    private static final String DE_OUTRA_ROTA = "aaaaaaaa-0000-0000-0000-000000000209"; // helena

    @Container
    @ServiceConnection
    static final PostgreSQLContainer<?> postgres = new PostgreSQLContainer<>("postgres:16");

    @MockitoBean FcmPort fcmPort;
    @MockitoSpyBean DeviceTokenJpaRepository deviceTokenJpa;

    @Autowired PublishNotificationUseCase publishNotificationUseCase;
    @Autowired DailyListRepositoryPort dailyListRepository;
    @Autowired JdbcTemplate jdbc;
    @Autowired RegisterDeviceTokenUseCase registerDeviceToken;
    @Autowired RemoveDeviceTokenUseCase removeDeviceToken;
    @Autowired DeviceTokenRepositoryPort deviceTokenRepository;
    @Autowired ListNotificationsUseCase listNotifications;

    @BeforeEach
    void cenario() {
        // Estado do banco é da classe inteira (sem @Transactional): cada teste
        // começa só com os tokens do cenário.
        jdbc.update("DELETE FROM device_tokens");
        jdbc.update("""
                INSERT INTO routes (id, name, description, is_active, open_time, close_time)
                VALUES (?, 'Outra rota', 'Rota de teste', TRUE, '00:00:00', '16:00:00')
                ON CONFLICT (id) DO NOTHING""", OUTRA_ROTA);
        jdbc.update("DELETE FROM route_members WHERE user_id = ?::uuid", DE_OUTRA_ROTA);
        jdbc.update("INSERT INTO route_members (user_id, route_id) VALUES (?::uuid, ?)", DE_OUTRA_ROTA, OUTRA_ROTA);
        token(INSCRITO, "t-inscrito");
        token(MEMBRO, "t-membro");
        token(DE_OUTRA_ROTA, "t-outra-rota");
    }

    private void token(String userId, String token) {
        jdbc.update("""
                INSERT INTO device_tokens (user_id, token, platform) VALUES (?::uuid, ?, 'android')
                ON CONFLICT (token) DO NOTHING""", userId, token);
    }

    @SuppressWarnings("unchecked")
    private List<String> tokensDoPush(String titulo) {
        ArgumentCaptor<List<String>> tokens = ArgumentCaptor.forClass(List.class);
        verify(fcmPort, atLeastOnce()).sendToTokens(tokens.capture(), eq(titulo), org.mockito.ArgumentMatchers.anyString());
        return tokens.getValue();
    }

    // Caso do teste cadaAvisoChegaSoAQuemDeve().
    private void pushDeRotaNaoAlcancaOutraRota() {
        publishNotificationUseCase.publish("Atraso na rota", "Saída às 7h10", ROTA, 6, null);

        assertThat(tokensDoPush("Atraso na rota"))
                .contains("t-inscrito", "t-membro")
                .doesNotContain("t-outra-rota");
    }

    /** RF14 / Tabela 4.12: o envio geral chega a todos, de qualquer rota (RN20). */
    // Caso do teste cadaAvisoChegaSoAQuemDeve().
    private void avisoGeralChegaATodasAsRotas() {
        publishNotificationUseCase.publish("Feriado", "Sem transporte amanhã", null, 24, null);

        assertThat(tokensDoPush("Feriado")).contains("t-inscrito", "t-membro", "t-outra-rota");
        assertThat(listNotifications.listFor(UUID.fromString(DE_OUTRA_ROTA)))
                .extracting(n -> n.getTitle()).contains("Feriado");
    }

    // Caso do teste cadaAvisoChegaSoAQuemDeve().
    private void acaoDoTrajetoVaiSoParaInscritos() {
        DailyList lista = dailyListRepository.findById(LISTA_DO_DIA).orElseThrow();

        publishNotificationUseCase.publishForList("Trajeto iniciado", "O ônibus saiu", lista, 6);

        assertThat(tokensDoPush("Trajeto iniciado")).containsExactly("t-inscrito");
        Integer noMural = jdbc.queryForObject(
                "SELECT count(*) FROM notifications WHERE title = 'Trajeto iniciado' AND route_id = ?",
                Integer.class, ROTA);
        assertThat(noMural).isEqualTo(1);
    }

    private String donoDoToken(String token) {
        return jdbc.queryForObject("SELECT user_id::text FROM device_tokens WHERE token = ?", String.class, token);
    }

    /** Mesmo celular, outra conta: o token muda de dono em vez de dar 500 na UNIQUE. */
    // Caso do teste cadaAvisoChegaSoAQuemDeve().
    private void tokenDeOutraContaPassaParaAContaAtualNoBanco() {
        token(MEMBRO, "t-compartilhado");

        registerDeviceToken.execute(UUID.fromString(INSCRITO), "t-compartilhado", "android");

        assertThat(donoDoToken("t-compartilhado")).isEqualTo(INSCRITO);
    }

    // Caso do teste cadaAvisoChegaSoAQuemDeve().
    private void logoutDeUmAparelhoMantemOsOutrosEInvalidosSaem() {
        token(MEMBRO, "t-celular");
        token(MEMBRO, "t-tablet");
        token(MEMBRO, "t-velho");

        removeDeviceToken.execute(UUID.fromString(MEMBRO), "t-celular");
        deviceTokenRepository.deleteByTokenIn(List.of("t-velho"));

        assertThat(jdbc.queryForList("SELECT token FROM device_tokens WHERE user_id = ?::uuid", String.class, MEMBRO))
                .contains("t-tablet", "t-membro")
                .doesNotContain("t-celular", "t-velho");
    }

    // A limpeza de tokens inválidos é manutenção: se ela falhar, o aviso
    // gravado na mesma chamada não pode ser desfeito (transação própria).
    // Caso do teste cadaAvisoChegaSoAQuemDeve().
    private void falhaAoLimparTokenInvalidoNaoDesfazOAviso() {
        org.mockito.Mockito.when(fcmPort.sendToTokens(org.mockito.ArgumentMatchers.anyList(),
                eq("Aviso com limpeza"), org.mockito.ArgumentMatchers.anyString())).thenReturn(List.of("t-membro"));
        org.mockito.Mockito.doThrow(new org.springframework.dao.DataIntegrityViolationException("falha simulada"))
                .when(deviceTokenJpa).deleteByTokenIn(org.mockito.ArgumentMatchers.anyList());

        publishNotificationUseCase.publish("Aviso com limpeza", "Texto", ROTA, 6, null);

        Integer noMural = jdbc.queryForObject(
                "SELECT count(*) FROM notifications WHERE title = 'Aviso com limpeza'", Integer.class);
        assertThat(noMural).isEqualTo(1);
    }

    @Test
    void cadaAvisoChegaSoAQuemDeve() throws Exception {
        pushDeRotaNaoAlcancaOutraRota();
        novoCaso();
        avisoGeralChegaATodasAsRotas();
        novoCaso();
        acaoDoTrajetoVaiSoParaInscritos();
        novoCaso();
        tokenDeOutraContaPassaParaAContaAtualNoBanco();
        novoCaso();
        logoutDeUmAparelhoMantemOsOutrosEInvalidosSaem();
        novoCaso();
        falhaAoLimparTokenInvalidoNaoDesfazOAviso();
    }

    /** Volta ao estado de um teste novo: o caso seguinte não herda mocks nem estado. */
    private void novoCaso() throws Exception {
        org.mockito.Mockito.reset(fcmPort, deviceTokenJpa);
        cenario();
    }
}
