package com.smartboarding.smartboarding_api.application.notification;

import com.smartboarding.smartboarding_api.domain.institution.entity.Institution;
import com.smartboarding.smartboarding_api.domain.membership.entity.RouteMember;
import com.smartboarding.smartboarding_api.domain.membership.port.out.RouteMemberRepositoryPort;
import com.smartboarding.smartboarding_api.domain.notification.entity.Notification;
import com.smartboarding.smartboarding_api.domain.notification.port.out.DeviceTokenRepositoryPort;
import com.smartboarding.smartboarding_api.domain.notification.port.out.FcmPort;
import com.smartboarding.smartboarding_api.domain.notification.port.out.NotificationRepositoryPort;
import com.smartboarding.smartboarding_api.domain.user.entity.Role;
import com.smartboarding.smartboarding_api.domain.user.entity.User;
import com.smartboarding.smartboarding_api.domain.user.port.out.UserRepositoryPort;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.ArgumentCaptor;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.mockito.junit.jupiter.MockitoSettings;
import org.mockito.quality.Strictness;

import java.time.*;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyList;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.Mockito.*;

@ExtendWith(MockitoExtension.class)
@MockitoSettings(strictness = Strictness.LENIENT)
class NotificationUseCaseImplTest {

    private static final LocalDateTime NOW = LocalDateTime.of(2026, 8, 28, 12, 0);

    @Mock FcmPort fcmPort;
    @Mock DeviceTokenRepositoryPort deviceTokenRepository;
    @Mock NotificationRepositoryPort notificationRepository;
    @Mock UserRepositoryPort userRepository;
    @Mock RouteMemberRepositoryPort routeMemberRepository;

    private NotificationUseCaseImpl useCase() {
        var clock = Clock.fixed(NOW.atZone(ZoneId.systemDefault()).toInstant(), ZoneId.systemDefault());
        return new NotificationUseCaseImpl(fcmPort, deviceTokenRepository,
                notificationRepository, userRepository, routeMemberRepository, clock);
    }

    // Caso do teste publicacaoDoAviso().
    private void publicarComDuracaoDefineAExpiracao() {
        when(notificationRepository.save(any())).thenAnswer(inv -> inv.getArgument(0));
        when(deviceTokenRepository.findAllTokens()).thenReturn(List.of("tok"));

        useCase().publish("Atraso", "O ônibus vai atrasar", null, 6, UUID.randomUUID());

        ArgumentCaptor<Notification> captor = ArgumentCaptor.forClass(Notification.class);
        verify(notificationRepository).save(captor.capture());
        assertThat(captor.getValue().getExpiresAt()).isEqualTo(NOW.plusHours(6));
    }

    // Caso do teste publicacaoDoAviso().
    private void publicarSemDuracaoNaoExpira() {
        when(notificationRepository.save(any())).thenAnswer(inv -> inv.getArgument(0));
        when(deviceTokenRepository.findAllTokens()).thenReturn(List.of());

        useCase().publish("Aviso", "Mensagem", null, null, UUID.randomUUID());

        ArgumentCaptor<Notification> captor = ArgumentCaptor.forClass(Notification.class);
        verify(notificationRepository).save(captor.capture());
        assertThat(captor.getValue().getExpiresAt()).isNull();
    }

    // Caso do teste publicacaoDoAviso().
    private void falhaNoPushNaoDesfazOAvisoGravado() {
        when(notificationRepository.save(any())).thenAnswer(inv -> inv.getArgument(0));
        when(deviceTokenRepository.findAllTokens()).thenReturn(List.of("tok"));
        doThrow(new RuntimeException("FCM fora do ar"))
                .when(fcmPort).sendToTokens(anyList(), anyString(), anyString());

        var saved = useCase().publish("Aviso", "Mensagem", null, 1, UUID.randomUUID());

        assertThat(saved.getTitle()).isEqualTo("Aviso");
        verify(notificationRepository).save(any());
    }

    @Test
    void alunoVeGeraisEOsDasRotasDele() {
        var studentId = UUID.randomUUID();
        var routeId = UUID.randomUUID();
        when(userRepository.findById(studentId)).thenReturn(Optional.of(User.builder()
                .id(studentId).role(Role.STUDENT).build()));
        when(routeMemberRepository.findAllByUserId(studentId)).thenReturn(List.of(
                RouteMember.builder().userId(studentId).routeId(routeId).build()));
        when(notificationRepository.findVisible(List.of(routeId), NOW)).thenReturn(List.of(
                Notification.builder().title("Geral").build()));

        var result = useCase().listFor(studentId);

        assertThat(result).hasSize(1);
        verify(notificationRepository).findVisible(List.of(routeId), NOW);
        verify(notificationRepository, never()).findAll();
    }

    @Test
    void alunoEmDuasRotasVeOsAvisosDasDuas() {
        var studentId = UUID.randomUUID();
        var rotaA = UUID.randomUUID();
        var rotaB = UUID.randomUUID();
        when(userRepository.findById(studentId)).thenReturn(Optional.of(User.builder()
                .id(studentId).role(Role.STUDENT).build()));
        when(routeMemberRepository.findAllByUserId(studentId)).thenReturn(List.of(
                RouteMember.builder().userId(studentId).routeId(rotaA).build(),
                RouteMember.builder().userId(studentId).routeId(rotaB).build()));

        useCase().listFor(studentId);

        verify(notificationRepository).findVisible(List.of(rotaA, rotaB), NOW);
    }

    @Test
    void adminVeTodosInclusiveExpirados() {
        var adminId = UUID.randomUUID();
        when(userRepository.findById(adminId)).thenReturn(Optional.of(
                User.builder().id(adminId).role(Role.ADMIN).build()));
        when(notificationRepository.findAll()).thenReturn(List.of(
                Notification.builder().title("A").build(),
                Notification.builder().title("B").build()));

        assertThat(useCase().listFor(adminId)).hasSize(2);
        verify(notificationRepository, never()).findVisible(any(), any());
    }

    // Caso do teste destinatariosDoPush().
    private void pushDirigidoUsaSoOsTokensDaquelesUsuario() {
        UUID userId = UUID.randomUUID();
        when(deviceTokenRepository.findByUserId(userId)).thenReturn(List.of(
                com.smartboarding.smartboarding_api.domain.notification.entity.DeviceToken.builder()
                        .token("tok-a").build(),
                com.smartboarding.smartboarding_api.domain.notification.entity.DeviceToken.builder()
                        .token("tok-b").build()));

        useCase().execute(userId, "Advertência", "Você entrou fora do horário");

        verify(fcmPort).sendToTokens(List.of("tok-a", "tok-b"),
                "Advertência", "Você entrou fora do horário");
    }

    // Caso do teste destinatariosDoPush().
    private void usuarioSemDispositivoNaoChamaOFcm() {
        UUID userId = UUID.randomUUID();
        when(deviceTokenRepository.findByUserId(userId)).thenReturn(List.of());

        useCase().execute(userId, "Advertência", "corpo");

        verify(fcmPort, never()).sendToTokens(anyList(), anyString(), anyString());
    }

    // Caso do teste remocaoDeAvisos().
    private void deleteAllVazioNaoChamaORepositorio() {
        useCase().deleteAll(List.of());

        verify(notificationRepository, never()).deleteAllById(any());
    }

    // Caso do teste remocaoDeAvisos().
    private void deleteAllRepassaOsIds() {
        var ids = List.of(UUID.randomUUID(), UUID.randomUUID());

        useCase().deleteAll(ids);

        verify(notificationRepository).deleteAllById(ids);
    }

    @Test
    void adminVeTodosOsAvisos() {
        UUID adminId = UUID.randomUUID();
        when(userRepository.findById(adminId)).thenReturn(Optional.of(
                User.builder().id(adminId).role(Role.ADMIN).build()));
        var todos = List.of(Notification.builder().build());
        when(notificationRepository.findAll()).thenReturn(todos);

        assertThat(useCase().listFor(adminId)).isEqualTo(todos);
        verify(notificationRepository, never()).findVisible(any(), any());
    }

    @Test
    void alunoSemRotaNenhumaRecebeSoOsAvisosGerais() {
        UUID studentId = UUID.randomUUID();
        when(userRepository.findById(studentId)).thenReturn(Optional.of(
                User.builder().id(studentId).role(Role.STUDENT).build()));

        useCase().listFor(studentId);

        verify(notificationRepository).findVisible(List.of(), NOW);
    }

    @Test
    void alunoRecebeOsAvisosDaRotaDaSuaInstituicao() {
        UUID studentId = UUID.randomUUID();
        UUID routeId = UUID.randomUUID();
        when(userRepository.findById(studentId)).thenReturn(Optional.of(
                User.builder().id(studentId).role(Role.STUDENT).build()));
        when(routeMemberRepository.findAllByUserId(studentId)).thenReturn(List.of(
                RouteMember.builder().userId(studentId).routeId(routeId).build()));

        useCase().listFor(studentId);

        verify(notificationRepository).findVisible(List.of(routeId), NOW);
    }

    // Tabela 4.12 (UC09): o aviso de uma rota "não chega aos alunos das demais rotas".
    // Caso do teste destinatariosDoPush().
    private void avisoDeRotaVaiSoParaMembrosDaRota() {
        UUID rota = UUID.randomUUID();
        when(notificationRepository.save(any())).thenAnswer(inv -> inv.getArgument(0));
        when(deviceTokenRepository.findTokensOfRouteMembers(rota)).thenReturn(List.of("membro"));

        useCase().publish("Atraso", "O ônibus vai atrasar", rota, 6, UUID.randomUUID());

        verify(fcmPort).sendToTokens(List.of("membro"), "Atraso", "O ônibus vai atrasar");
        verify(deviceTokenRepository, never()).findAllTokens();
    }

    // UC do trajeto: "os alunos inscritos recebem uma notificação a cada ação". O aviso
    // continua gravado para a rota inteira (mural).
    // Caso do teste destinatariosDoPush().
    private void acaoDoTrajetoVaiSoParaInscritos() {
        UUID rota = UUID.randomUUID();
        UUID listaId = UUID.randomUUID();
        var lista = com.smartboarding.smartboarding_api.domain.list.entity.DailyList.builder()
                .id(listaId)
                .route(com.smartboarding.smartboarding_api.domain.route.entity.Route.builder()
                        .id(rota).name("Rota").build())
                .build();
        when(notificationRepository.save(any())).thenAnswer(inv -> inv.getArgument(0));
        when(deviceTokenRepository.findTokensOfActiveEntries(listaId)).thenReturn(List.of("inscrito"));

        Notification salvo = useCase().publishForList("Trajeto iniciado", "Saiu", lista, 6);

        assertThat(salvo.getRouteId()).isEqualTo(rota);
        verify(fcmPort).sendToTokens(List.of("inscrito"), "Trajeto iniciado", "Saiu");
        verify(deviceTokenRepository, never()).findTokensOfRouteMembers(any());
        verify(deviceTokenRepository, never()).findAllTokens();
    }

    // Caso do teste destinatariosDoPush().
    private void semAparelhoNaoChamaFcm() {
        UUID rota = UUID.randomUUID();
        when(notificationRepository.save(any())).thenAnswer(inv -> inv.getArgument(0));
        when(deviceTokenRepository.findTokensOfRouteMembers(rota)).thenReturn(List.of());

        useCase().publish("Aviso", "Mensagem", rota, null, null);

        verify(notificationRepository).save(any());
        verify(fcmPort, never()).sendToTokens(anyList(), anyString(), anyString());
    }

    // Caso do teste limpezaDeTokensInvalidos().
    private void tokensInvalidosSaoApagados() {
        UUID rota = UUID.randomUUID();
        when(notificationRepository.save(any())).thenAnswer(inv -> inv.getArgument(0));
        when(deviceTokenRepository.findTokensOfRouteMembers(rota)).thenReturn(List.of("t1", "t2"));
        when(fcmPort.sendToTokens(List.of("t1", "t2"), "Aviso", "Mensagem")).thenReturn(List.of("t2"));

        useCase().publish("Aviso", "Mensagem", rota, null, null);

        verify(deviceTokenRepository).deleteByTokenIn(List.of("t2"));
    }

    // Caso do teste limpezaDeTokensInvalidos().
    private void semTokenInvalidoNaoApagaNada() {
        UUID usuario = UUID.randomUUID();
        when(deviceTokenRepository.findByUserId(usuario)).thenReturn(List.of(
                com.smartboarding.smartboarding_api.domain.notification.entity.DeviceToken.builder().token("t1").build()));
        when(fcmPort.sendToTokens(List.of("t1"), "Oi", "Msg")).thenReturn(List.of());

        useCase().execute(usuario, "Oi", "Msg");

        verify(deviceTokenRepository, never()).deleteByTokenIn(anyList());
    }

    // Caso do teste limpezaDeTokensInvalidos().
    private void falhaNaLimpezaDeTokensNaoChegaAQuemEnviou() {
        UUID usuario = UUID.randomUUID();
        when(deviceTokenRepository.findByUserId(usuario)).thenReturn(List.of(
                com.smartboarding.smartboarding_api.domain.notification.entity.DeviceToken.builder().token("t1").build()));
        when(fcmPort.sendToTokens(List.of("t1"), "Oi", "Msg")).thenReturn(List.of("t1"));
        doThrow(new RuntimeException("banco fora")).when(deviceTokenRepository).deleteByTokenIn(anyList());

        org.assertj.core.api.Assertions.assertThatCode(() -> useCase().execute(usuario, "Oi", "Msg"))
                .doesNotThrowAnyException();
    }

    @Test
    void publicacaoDoAviso() throws Exception {
        publicarComDuracaoDefineAExpiracao();
        novoCaso();
        publicarSemDuracaoNaoExpira();
        novoCaso();
        falhaNoPushNaoDesfazOAvisoGravado();
    }

    @Test
    void destinatariosDoPush() throws Exception {
        avisoDeRotaVaiSoParaMembrosDaRota();
        novoCaso();
        acaoDoTrajetoVaiSoParaInscritos();
        novoCaso();
        semAparelhoNaoChamaFcm();
        novoCaso();
        pushDirigidoUsaSoOsTokensDaquelesUsuario();
        novoCaso();
        usuarioSemDispositivoNaoChamaOFcm();
    }

    @Test
    void limpezaDeTokensInvalidos() throws Exception {
        tokensInvalidosSaoApagados();
        novoCaso();
        semTokenInvalidoNaoApagaNada();
        novoCaso();
        falhaNaLimpezaDeTokensNaoChegaAQuemEnviou();
    }

    @Test
    void remocaoDeAvisos() throws Exception {
        deleteAllVazioNaoChamaORepositorio();
        novoCaso();
        deleteAllRepassaOsIds();
    }

    /** Volta ao estado de um teste novo: o caso seguinte não herda mocks nem estado. */
    private void novoCaso() throws Exception {
        org.mockito.Mockito.reset(fcmPort, deviceTokenRepository, notificationRepository, userRepository, routeMemberRepository);
    }
}
