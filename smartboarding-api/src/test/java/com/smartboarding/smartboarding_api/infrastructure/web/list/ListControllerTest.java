package com.smartboarding.smartboarding_api.infrastructure.web.list;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.smartboarding.smartboarding_api.domain.institution.entity.Institution;
import com.smartboarding.smartboarding_api.domain.institution.port.out.InstitutionRepositoryPort;
import com.smartboarding.smartboarding_api.domain.list.entity.DailyList;
import com.smartboarding.smartboarding_api.domain.list.entity.ListEntry;
import com.smartboarding.smartboarding_api.domain.list.entity.ListStatus;
import com.smartboarding.smartboarding_api.domain.list.entity.TripType;
import com.smartboarding.smartboarding_api.domain.list.port.in.AddEntryUseCase;
import com.smartboarding.smartboarding_api.domain.warning.port.in.EnrollByAdminUseCase;
import com.smartboarding.smartboarding_api.domain.list.port.in.FindListUseCase;
import com.smartboarding.smartboarding_api.domain.list.port.in.ManageDailyListUseCase;
import com.smartboarding.smartboarding_api.domain.list.port.in.RemoveEntryUseCase;
import com.smartboarding.smartboarding_api.domain.list.port.out.ListEntryRepositoryPort;
import com.smartboarding.smartboarding_api.domain.report.port.out.ReportRepositoryPort;
import com.smartboarding.smartboarding_api.domain.route.entity.Route;
import com.smartboarding.smartboarding_api.domain.stop.port.in.ManageStopsUseCase;
import com.smartboarding.smartboarding_api.domain.user.entity.Role;
import com.smartboarding.smartboarding_api.domain.user.entity.User;
import com.smartboarding.smartboarding_api.domain.vehicle.entity.Vehicle;
import com.smartboarding.smartboarding_api.domain.user.port.out.UserRepositoryPort;
import com.smartboarding.smartboarding_api.domain.vehicle.port.out.VehicleRepositoryPort;
import com.smartboarding.smartboarding_api.infrastructure.web.WebMvcTestSupport;
import com.smartboarding.smartboarding_api.shared.exception.ConflictException;
import com.smartboarding.smartboarding_api.shared.exception.NotFoundException;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.webmvc.test.autoconfigure.WebMvcTest;
import org.springframework.http.MediaType;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;

import java.time.LocalDate;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.patch;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@WebMvcTest(ListController.class)
// O assembler real, não um mock: estes testes verificam o que ele monta
// (contagem por instituição, veículo proposto, tempo de viagem).
@org.springframework.context.annotation.Import({ListResponseAssembler.class, ListControllerTest.RelogioDepoisDoHorario.class})
class ListControllerTest extends WebMvcTestSupport {

    /** 09/09/2026 às 17:00, depois do fechamento padrão (16:00) da rota de `lista()`. */
    @org.springframework.boot.test.context.TestConfiguration
    static class RelogioDepoisDoHorario {
        @org.springframework.context.annotation.Bean
        java.time.Clock clock() {
            return java.time.Clock.fixed(java.time.Instant.parse("2026-09-09T20:00:00Z"),
                    java.time.ZoneId.of("America/Sao_Paulo"));
        }
    }

    private static final UUID LIST_ID = UUID.fromString("aaaaaaaa-0000-0000-0000-000000000001");
    private static final UUID ROUTE_ID = UUID.fromString("bbbbbbbb-0000-0000-0000-000000000001");
    private static final UUID INSTITUTION_ID = UUID.fromString("cccccccc-0000-0000-0000-000000000001");

    @Autowired MockMvc mvc;

    @MockitoBean FindListUseCase findListUseCase;
    @MockitoBean AddEntryUseCase addEntryUseCase;
    @MockitoBean RemoveEntryUseCase removeEntryUseCase;
    @MockitoBean ListEntryRepositoryPort listEntryRepository;
    @MockitoBean UserRepositoryPort userRepository;
    @MockitoBean VehicleRepositoryPort vehicleRepository;
    @MockitoBean InstitutionRepositoryPort institutionRepository;
    @MockitoBean ReportRepositoryPort reportRepository;
    @MockitoBean ObjectMapper objectMapper;
    @MockitoBean ManageStopsUseCase manageStopsUseCase;
    @MockitoBean ManageDailyListUseCase manageDailyListUseCase;
    @MockitoBean EnrollByAdminUseCase enrollByAdminUseCase;
    @MockitoBean com.smartboarding.smartboarding_api.domain.membership.port.out.RouteMemberRepositoryPort
            routeMemberRepository;

    private User aluno;

    @BeforeEach
    void setUp() {
        aluno = User.builder().id(STUDENT_ID).email("fernanda@edu.unifor.br")
                .fullName("Fernanda Lima").institutionId(INSTITUTION_ID)
                .role(com.smartboarding.smartboarding_api.domain.user.entity.Role.STUDENT)
                .build();
        when(userRepository.findByEmail("fernanda@edu.unifor.br")).thenReturn(Optional.of(aluno));
        when(userRepository.findByEmail("naiara@admin.com")).thenReturn(Optional.of(
                User.builder().id(ADMIN_ID).email("naiara@admin.com").fullName("Naiara").build()));
        when(institutionRepository.findAll()).thenReturn(List.of(
                Institution.builder().id(INSTITUTION_ID).name("Unifor").routeId(ROUTE_ID).build()));
        when(vehicleRepository.findAllByRouteId(any())).thenReturn(List.of());
        when(manageStopsUseCase.listByRoute(any())).thenReturn(List.of());
        when(listEntryRepository.findAllByDailyListIdAndIsActiveTrue(any())).thenReturn(List.of());
        when(listEntryRepository.findByUserIdAndDailyListId(any(), any())).thenReturn(Optional.empty());
        when(reportRepository.findByDailyListId(any())).thenReturn(Optional.empty());
        when(userRepository.findById(STUDENT_ID)).thenReturn(Optional.of(aluno));
        when(routeMemberRepository.existsByUserIdAndRouteId(STUDENT_ID, ROUTE_ID)).thenReturn(true);
        when(userRepository.findById(ADMIN_ID)).thenReturn(Optional.of(
                User.builder().id(ADMIN_ID).email("naiara@admin.com").fullName("Naiara")
                        .institutionId(INSTITUTION_ID)
                        .role(com.smartboarding.smartboarding_api.domain.user.entity.Role.ADMIN)
                        .build()));
    }

    private void rotaComDuasInstituicoes() {
        when(manageStopsUseCase.listByRoute(any())).thenReturn(List.of(
                com.smartboarding.smartboarding_api.domain.stop.entity.Stop.builder()
                        .id(UUID.randomUUID()).name("Rodoviária").sequence(1)
                        .isMainPoint(true).avgMinutesFromStart(1).build(),
                com.smartboarding.smartboarding_api.domain.stop.entity.Stop.builder()
                        .id(UUID.randomUUID()).name("Unifor").sequence(2)
                        .isMainPoint(true).institutionId(INSTITUTION_ID)
                        .avgMinutesFromStart(42).build()));
    }

    private DailyList lista() {
        return DailyList.builder().id(LIST_ID).date(LocalDate.of(2026, 9, 9))
                .status(ListStatus.OPEN)
                .route(Route.builder().id(ROUTE_ID).name("Rota Universitária").build())
                .build();
    }

    private ListEntry inscricao() {
        return ListEntry.builder().id(UUID.randomUUID()).user(aluno)
                .dailyList(lista()).tripType(TripType.ROUND_TRIP).isActive(true).build();
    }

    @Test
    void semAutenticacaoDevolve401() throws Exception {
        mvc.perform(get("/api/lists/today")).andExpect(status().isUnauthorized());

        verify(findListUseCase, never()).findTodayLists(any());
    }

    @Test
    void listaDeHojeUsaOUsuarioDoToken() throws Exception {
        when(findListUseCase.findTodayLists(STUDENT_ID)).thenReturn(List.of(lista()));

        mvc.perform(get("/api/lists/today").with(student()))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data[0].id").value(LIST_ID.toString()));

        verify(findListUseCase).findTodayLists(STUDENT_ID);
    }

    @Test
    void tokenDeUsuarioApagadoDevolve401() throws Exception {
        when(userRepository.findByEmail("fernanda@edu.unifor.br")).thenReturn(Optional.empty());

        mvc.perform(get("/api/lists/today").with(student()))
                .andExpect(status().isUnauthorized());
    }

    @Test
    void byDateEDoAdminERepassaADataDoQueryParam() throws Exception {
        when(manageDailyListUseCase.findByDate(any())).thenReturn(List.of(lista()));

        mvc.perform(get("/api/lists").param("date", "2026-09-09").with(student()))
                .andExpect(status().isForbidden());

        mvc.perform(get("/api/lists").param("date", "2026-09-09").with(admin()))
                .andExpect(status().isOk());

        verify(manageDailyListUseCase).findByDate(LocalDate.of(2026, 9, 9));
    }

    @Test
    void entrarNaListaSemCorpoAssumeIdaEVolta() throws Exception {
        when(addEntryUseCase.add(STUDENT_ID, LIST_ID, TripType.ROUND_TRIP)).thenReturn(inscricao());

        mvc.perform(post("/api/lists/{id}/entries", LIST_ID).with(student()))
                .andExpect(status().isCreated());

        verify(addEntryUseCase).add(STUDENT_ID, LIST_ID, TripType.ROUND_TRIP);
    }

    @Test
    void entrarNaListaComDirecaoExplicita() throws Exception {
        when(addEntryUseCase.add(STUDENT_ID, LIST_ID, TripType.TO_CAMPUS)).thenReturn(inscricao());

        mvc.perform(post("/api/lists/{id}/entries", LIST_ID).with(student())
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"tripType":"TO_CAMPUS"}"""))
                .andExpect(status().isCreated());

        verify(addEntryUseCase).add(STUDENT_ID, LIST_ID, TripType.TO_CAMPUS);
    }

    @Test
    void listaFechadaDevolve409() throws Exception {
        when(addEntryUseCase.add(any(), any(), any()))
                .thenThrow(new ConflictException("LIST_CLOSED", "A lista já foi fechada."));

        mvc.perform(post("/api/lists/{id}/entries", LIST_ID).with(student()))
                .andExpect(status().isConflict())
                .andExpect(jsonPath("$.code").value("LIST_CLOSED"));
    }

    @Test
    void listaInexistenteDevolve404() throws Exception {
        when(findListUseCase.findById(any()))
                .thenThrow(new NotFoundException("Lista não encontrada"));

        mvc.perform(get("/api/lists/{id}", LIST_ID).with(student()))
                .andExpect(status().isNotFound());
    }

    @Test
    void sairDaListaRemoveOProprioUsuario() throws Exception {
        mvc.perform(delete("/api/lists/{id}/entries", LIST_ID).with(student()))
                .andExpect(status().isOk());

        verify(removeEntryUseCase).remove(STUDENT_ID, LIST_ID);
    }

    @Test
    void alunoNaoPodeInscreverOutroPeloEndpointDeAdmin() throws Exception {
        mvc.perform(post("/api/lists/{id}/entries/admin", LIST_ID).with(student())
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"userId":"11111111-1111-1111-1111-111111111111","issueWarning":false}"""))
                .andExpect(status().isForbidden());

        verify(enrollByAdminUseCase, never())
                .enroll(any(), any(), any(), anyBooleanOrNull(), any(), any());
    }

    private static boolean anyBooleanOrNull() {
        return org.mockito.ArgumentMatchers.anyBoolean();
    }

    @Test
    void adminInscreveAlunoDecidindoSeAdverte() throws Exception {
        when(enrollByAdminUseCase.enroll(eq(LIST_ID), eq(STUDENT_ID), eq(TripType.ROUND_TRIP),
                eq(true), eq("Entrou fora do horário"), eq(ADMIN_ID))).thenReturn(inscricao());

        mvc.perform(post("/api/lists/{id}/entries/admin", LIST_ID).with(admin())
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"userId":"11111111-1111-1111-1111-111111111111",\
                                "issueWarning":true,"warningReason":"Entrou fora do horário"}"""))
                .andExpect(status().isCreated());

        verify(enrollByAdminUseCase).enroll(LIST_ID, STUDENT_ID, TripType.ROUND_TRIP,
                true, "Entrou fora do horário", ADMIN_ID);
    }

    @Test
    void adminRemoveInscritoPeloId() throws Exception {
        mvc.perform(delete("/api/lists/{id}/entries/{userId}", LIST_ID, STUDENT_ID).with(admin()))
                .andExpect(status().isOk());

        verify(removeEntryUseCase).remove(STUDENT_ID, LIST_ID);
    }

    // Caso do teste criacaoDaLista().
    private void criarListaEDoAdmin() throws Exception {
        mvc.perform(post("/api/lists").with(student())
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"routeId":"bbbbbbbb-0000-0000-0000-000000000001","date":"2026-09-10"}"""))
                .andExpect(status().isForbidden());

        verify(manageDailyListUseCase, never()).create(any(), any(), any());
    }

    @Test
    void mudarStatusExigeMotivo() throws Exception {
        mvc.perform(patch("/api/lists/{id}", LIST_ID).with(admin())
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"status":"CLOSED"}"""))
                .andExpect(status().isBadRequest());

        verify(manageDailyListUseCase, never()).setStatus(any(), any(), any());
    }

    @Test
    void mudarStatusComMotivoChegaNoUseCase() throws Exception {
        when(manageDailyListUseCase.setStatus(eq(LIST_ID), eq(ListStatus.CLOSED), any()))
                .thenReturn(lista());

        mvc.perform(patch("/api/lists/{id}", LIST_ID).with(admin())
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"status":"CLOSED","reason":"Ônibus quebrou"}"""))
                .andExpect(status().isOk());

        verify(manageDailyListUseCase).setStatus(LIST_ID, ListStatus.CLOSED, "Ônibus quebrou");
    }

    @Test
    void apagarListaEDoAdmin() throws Exception {
        mvc.perform(delete("/api/lists/{id}", LIST_ID).with(student()))
                .andExpect(status().isForbidden());

        mvc.perform(delete("/api/lists/{id}", LIST_ID).with(admin()))
                .andExpect(status().isOk());

        verify(manageDailyListUseCase).delete(LIST_ID);
    }

    @Test
    void historicoDePresencaUsaOUsuarioDoToken() throws Exception {
        when(findListUseCase.findMyAttendance(eq(STUDENT_ID), org.mockito.ArgumentMatchers.anyInt()))
                .thenReturn(List.of());

        mvc.perform(get("/api/lists/my-attendance").with(student()))
                .andExpect(status().isOk());

        verify(findListUseCase).findMyAttendance(eq(STUDENT_ID), org.mockito.ArgumentMatchers.anyInt());
    }

    @Test
    void inscritosDaListaSaemComONomeDaInstituicao() throws Exception {
        when(findListUseCase.findEntriesByList(LIST_ID)).thenReturn(List.of(inscricao()));

        mvc.perform(get("/api/lists/{id}/entries", LIST_ID).with(admin()))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data[0].institutionName").value("Unifor"));
    }

    // Caso do teste emailDosInscritos().
    private void alunoVeQuemEmbarcaMasNaoOEmailDeNinguem() throws Exception {
        when(findListUseCase.findEntriesByList(LIST_ID)).thenReturn(List.of(inscricao()));

        mvc.perform(get("/api/lists/{id}/entries", LIST_ID).with(student()))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data[0].fullName").value("Fernanda Lima"))
                .andExpect(jsonPath("$.data[0].institutionName").value("Unifor"))
                .andExpect(jsonPath("$.data[0].email").doesNotExist());
    }

    // Caso do teste emailDosInscritos().
    private void adminContinuaRecebendoOEmailDosInscritos() throws Exception {
        when(findListUseCase.findEntriesByList(LIST_ID)).thenReturn(List.of(inscricao()));

        mvc.perform(get("/api/lists/{id}/entries", LIST_ID).with(admin()))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data[0].email").value("fernanda@edu.unifor.br"));
    }

    // Caso do teste emailDosInscritos().
    private void corpoDaListaNaoCarregaEmailNenhumParaAluno() throws Exception {
        when(findListUseCase.findEntriesByList(LIST_ID)).thenReturn(List.of(inscricao()));

        var body = mvc.perform(get("/api/lists/{id}/entries", LIST_ID).with(student()))
                .andReturn().getResponse().getContentAsString();

        org.assertj.core.api.Assertions.assertThat(body).doesNotContain("@");
    }

    private ListEntry inscricaoDe(String nome, UUID institutionId) {
        return ListEntry.builder().id(UUID.randomUUID())
                .user(User.builder().id(UUID.randomUUID()).fullName(nome)
                        .email(nome.toLowerCase() + "@edu.unifor.br")
                        .institutionId(institutionId).build())
                .dailyList(lista()).tripType(TripType.ROUND_TRIP).isActive(true).build();
    }

    @Test
    void contagemAgrupaPorInstituicaoEAcusaOsSemVinculo() throws Exception {
        UUID outra = UUID.fromString("cccccccc-0000-0000-0000-000000000002");
        when(institutionRepository.findAll()).thenReturn(List.of(
                Institution.builder().id(INSTITUTION_ID).name("Unifor").routeId(ROUTE_ID).build(),
                Institution.builder().id(outra).name("UECE").routeId(ROUTE_ID).build()));
        when(findListUseCase.findById(LIST_ID)).thenReturn(lista());
        when(listEntryRepository.findAllByDailyListIdAndIsActiveTrue(LIST_ID)).thenReturn(List.of(
                inscricaoDe("Fernanda", INSTITUTION_ID),
                inscricaoDe("Bruno", INSTITUTION_ID),
                inscricaoDe("Carla", outra),
                inscricaoDe("Sem vinculo", null)));

        mvc.perform(get("/api/lists/{id}", LIST_ID).with(admin()))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.entriesByInstitution[0].name").value("Sem instituição"))
                .andExpect(jsonPath("$.data.entriesByInstitution[0].count").value(1))
                .andExpect(jsonPath("$.data.entriesByInstitution[1].name").value("UECE"))
                .andExpect(jsonPath("$.data.entriesByInstitution[2].name").value("Unifor"))
                .andExpect(jsonPath("$.data.entriesByInstitution[2].count").value(2));
    }

    // Caso do teste veiculoPropostoNaLista().
    private void listaAbertaNaoTrazVeiculoProposto() throws Exception {
        when(findListUseCase.findById(LIST_ID)).thenReturn(lista());

        mvc.perform(get("/api/lists/{id}", LIST_ID).with(student()))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.proposedVehicles").isEmpty())
                .andExpect(jsonPath("$.data.capacityShortfall").value(0));

        verify(reportRepository, never()).findByDailyListId(any());
    }

    // Caso do teste veiculoPropostoNaLista().
    private void listaFechadaTrazOVeiculoPropostoDoRelatorio() throws Exception {
        var fechada = DailyList.builder().id(LIST_ID).date(LocalDate.of(2026, 9, 9))
                .status(ListStatus.CLOSED)
                .route(Route.builder().id(ROUTE_ID).name("Rota Universitária").build()).build();
        when(findListUseCase.findById(LIST_ID)).thenReturn(fechada);
        when(reportRepository.findByDailyListId(LIST_ID)).thenReturn(Optional.of(
                com.smartboarding.smartboarding_api.domain.report.entity.Report.builder()
                        .proposedVehicles("[{\"label\":\"Van 01\",\"capacity\":\"15\"}]")
                        .capacityShortfall(3).build()));
        when(objectMapper.readValue(org.mockito.ArgumentMatchers.anyString(),
                org.mockito.ArgumentMatchers.<com.fasterxml.jackson.core.type.TypeReference<Object>>any()))
                .thenReturn(List.of(java.util.Map.of("label", "Van 01", "capacity", "15")));

        mvc.perform(get("/api/lists/{id}", LIST_ID).with(admin()))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.proposedVehicles[0].label").value("Van 01"))
                .andExpect(jsonPath("$.data.proposedVehicles[0].capacity").value(15))
                .andExpect(jsonPath("$.data.capacityShortfall").value(3));
    }

    // Caso do teste veiculoPropostoNaLista().
    private void relatorioComJsonQuebradoNaoDerrubaATela() throws Exception {
        var fechada = DailyList.builder().id(LIST_ID).date(LocalDate.of(2026, 9, 9))
                .status(ListStatus.CLOSED)
                .route(Route.builder().id(ROUTE_ID).name("Rota Universitária").build()).build();
        when(findListUseCase.findById(LIST_ID)).thenReturn(fechada);
        when(reportRepository.findByDailyListId(LIST_ID)).thenReturn(Optional.of(
                com.smartboarding.smartboarding_api.domain.report.entity.Report.builder()
                        .proposedVehicles("{ nao e json valido").capacityShortfall(5).build()));
        when(objectMapper.readValue(org.mockito.ArgumentMatchers.anyString(),
                org.mockito.ArgumentMatchers.<com.fasterxml.jackson.core.type.TypeReference<Object>>any()))
                .thenThrow(new RuntimeException("json invalido"));

        mvc.perform(get("/api/lists/{id}", LIST_ID).with(admin()))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.proposedVehicles").isEmpty())
                .andExpect(jsonPath("$.data.capacityShortfall").value(5));
    }

    // Caso do teste criacaoDaLista().
    private void adminCriaListaERecebeAListaCriada() throws Exception {
        when(manageDailyListUseCase.create(eq(ROUTE_ID), any(), any())).thenReturn(lista());

        mvc.perform(post("/api/lists").with(admin())
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"routeId":"bbbbbbbb-0000-0000-0000-000000000001","date":"2026-09-10"}"""))
                .andExpect(status().isCreated());

        verify(manageDailyListUseCase).create(ROUTE_ID, LocalDate.of(2026, 9, 10), null);
    }

    // Caso do teste criacaoDaLista().
    private void criarListaRepassaOMotivo() throws Exception {
        when(manageDailyListUseCase.create(eq(ROUTE_ID), any(), any())).thenReturn(lista());

        mvc.perform(post("/api/lists").with(admin())
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"routeId":"bbbbbbbb-0000-0000-0000-000000000001","date":"2026-09-10","reason":"Ônibus extra"}"""))
                .andExpect(status().isCreated());

        verify(manageDailyListUseCase).create(ROUTE_ID, LocalDate.of(2026, 9, 10), "Ônibus extra");
    }

    // Caso do teste criacaoDaLista().
    private void listaExistenteNoMesmoDiaDevolve409() throws Exception {
        when(manageDailyListUseCase.create(any(), any(), any()))
                .thenThrow(new ConflictException("LIST_ALREADY_EXISTS", "Já existe lista dessa rota."));

        mvc.perform(post("/api/lists").with(admin())
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"routeId":"bbbbbbbb-0000-0000-0000-000000000001","date":"2026-09-10"}"""))
                .andExpect(status().isConflict())
                .andExpect(jsonPath("$.code").value("LIST_ALREADY_EXISTS"));
    }

    private void alunoNoBanco(boolean ativo) {
        when(jwtDecoder.decode(BEARER_REAL))
                .thenReturn(tokenComScope("fernanda@edu.unifor.br", "STUDENT"));
        when(userDetailsService.loadUserByUsername("fernanda@edu.unifor.br")).thenReturn(
                User.builder().id(STUDENT_ID).email("fernanda@edu.unifor.br")
                        .fullName("Fernanda Lima").role(Role.STUDENT).isActive(ativo).build());
        when(addEntryUseCase.add(STUDENT_ID, LIST_ID, TripType.ROUND_TRIP)).thenReturn(inscricao());
    }

    // Caso do teste alunoDesativado().
    private void alunoDesativadoNaoEntraNaListaDoDia() throws Exception {
        alunoNoBanco(false);

        mvc.perform(comBearerReal(post("/api/lists/{id}/entries", LIST_ID)))
                .andExpect(status().isUnauthorized());

        verify(addEntryUseCase, never()).add(any(), any(), any());
    }

    // Caso do teste alunoDesativado().
    private void alunoDesativadoNaoLeAListaDeHoje() throws Exception {
        alunoNoBanco(false);

        mvc.perform(comBearerReal(get("/api/lists/today")))
                .andExpect(status().isUnauthorized());

        verify(findListUseCase, never()).findTodayLists(any());
    }

    // Caso do teste alunoDesativado().
    private void alunoAtivoSegueEntrandoPeloTokenReal() throws Exception {
        alunoNoBanco(true);

        mvc.perform(comBearerReal(post("/api/lists/{id}/entries", LIST_ID)))
                .andExpect(status().isCreated());

        verify(addEntryUseCase).add(STUDENT_ID, LIST_ID, TripType.ROUND_TRIP);
    }

    /// A proposta ao vivo dimensiona pela direção de cada inscrição: o stub
    /// precisa da lista, não só da contagem.
    private void inscritosAtivos(int idaEVolta, int soIda, int soVolta) {
        var entries = new java.util.ArrayList<ListEntry>();
        java.util.function.BiConsumer<Integer, TripType> add = (n, tipo) -> {
            for (int i = 0; i < n; i++) {
                entries.add(ListEntry.builder().id(UUID.randomUUID()).tripType(tipo).isActive(true)
                        .user(User.builder().id(UUID.randomUUID()).institutionId(INSTITUTION_ID).build())
                        .build());
            }
        };
        add.accept(idaEVolta, TripType.ROUND_TRIP);
        add.accept(soIda, TripType.TO_CAMPUS);
        add.accept(soVolta, TripType.FROM_CAMPUS);
        when(listEntryRepository.findAllByDailyListIdAndIsActiveTrue(LIST_ID)).thenReturn(entries);
        when(listEntryRepository.countByDailyListIdAndIsActiveTrue(LIST_ID))
                .thenReturn((long) entries.size());
    }

    private void frota(int... capacidades) {
        var veiculos = new java.util.ArrayList<Vehicle>();
        for (int i = 0; i < capacidades.length; i++) {
            veiculos.add(Vehicle.builder().id(UUID.randomUUID()).routeId(ROUTE_ID)
                    .label(capacidades[i] >= 40 ? "Ônibus" : "Van")
                    .capacity(capacidades[i]).build());
        }
        when(vehicleRepository.findAllByRouteId(ROUTE_ID)).thenReturn(veiculos);
    }

    // Caso do teste veiculoPropostoNaLista().
    private void listaAbertaJaTrazOVeiculoRecomendado() throws Exception {
        frota(45, 15);
        when(findListUseCase.findTodayLists(STUDENT_ID)).thenReturn(List.of(lista()));
        inscritosAtivos(10, 0, 0);

        mvc.perform(get("/api/lists/today").with(student()))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data[0].proposedVehicles.length()").value(1))
                .andExpect(jsonPath("$.data[0].proposedVehicles[0].label").value("Van"))
                .andExpect(jsonPath("$.data[0].capacityShortfall").value(0));
    }

    // Caso do teste veiculoPropostoNaLista().
    private void aRecomendacaoAcompanhaOTotalDeConfirmados() throws Exception {
        frota(45, 15);
        when(findListUseCase.findTodayLists(STUDENT_ID)).thenReturn(List.of(lista()));
        inscritosAtivos(40, 0, 0);

        mvc.perform(get("/api/lists/today").with(student()))
                .andExpect(jsonPath("$.data[0].proposedVehicles.length()").value(1))
                .andExpect(jsonPath("$.data[0].proposedVehicles[0].label").value("Ônibus"));
    }

    // Caso do teste veiculoPropostoNaLista().
    private void frotaInsuficienteAparaceComoFaltaDeLugar() throws Exception {
        frota(15);
        when(findListUseCase.findTodayLists(STUDENT_ID)).thenReturn(List.of(lista()));
        inscritosAtivos(20, 0, 0);

        mvc.perform(get("/api/lists/today").with(student()))
                .andExpect(jsonPath("$.data[0].capacityShortfall").value(5));
    }

    // Caso do teste veiculoPropostoNaLista().
    private void listaAbertaPropoeVeiculoPeloMaiorSentido() throws Exception {
        frota(44, 15);
        when(findListUseCase.findTodayLists(STUDENT_ID)).thenReturn(List.of(lista()));
        inscritosAtivos(0, 30, 30);

        mvc.perform(get("/api/lists/today").with(student()))
                .andExpect(jsonPath("$.data[0].proposedVehicles.length()").value(1))
                .andExpect(jsonPath("$.data[0].proposedVehicles[0].capacity").value(44))
                .andExpect(jsonPath("$.data[0].capacityShortfall").value(0));
    }

    // Caso do teste veiculoPropostoNaLista().
    private void semConfirmadoNaoRecomendaVeiculo() throws Exception {
        frota(45, 15);
        when(findListUseCase.findTodayLists(STUDENT_ID)).thenReturn(List.of(lista()));
        when(listEntryRepository.countByDailyListIdAndIsActiveTrue(LIST_ID)).thenReturn(0L);

        mvc.perform(get("/api/lists/today").with(student()))
                .andExpect(jsonPath("$.data[0].proposedVehicles.length()").value(0))
                .andExpect(jsonPath("$.data[0].capacityShortfall").value(0));
    }

    // Caso do teste tempoDeViagemNoCard().
    private void oCardTrazOTempoAteAInstituicaoDoAluno() throws Exception {
        rotaComDuasInstituicoes();
        when(findListUseCase.findTodayLists(STUDENT_ID)).thenReturn(List.of(lista()));

        mvc.perform(get("/api/lists/today").with(student()))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data[0].myTripTime.stopName").value("Unifor"))
                .andExpect(jsonPath("$.data[0].myTripTime.avgMinutes").value(42))
                .andExpect(jsonPath("$.data[0].myTripTime.fallback").value(false));
    }

    // Caso do teste tempoDeViagemNoCard().
    private void semTempoCalculadoOCampoVemNulo() throws Exception {
        when(manageStopsUseCase.listByRoute(any())).thenReturn(List.of(
                com.smartboarding.smartboarding_api.domain.stop.entity.Stop.builder()
                        .id(UUID.randomUUID()).name("Unifor").sequence(1)
                        .isMainPoint(true).institutionId(INSTITUTION_ID).build()));
        when(findListUseCase.findTodayLists(STUDENT_ID)).thenReturn(List.of(lista()));

        mvc.perform(get("/api/lists/today").with(student()))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data[0].myTripTime").doesNotExist());
    }

    // Caso do teste tempoDeViagemNoCard().
    private void oAdminNaoTemTempoDeViagem() throws Exception {
        rotaComDuasInstituicoes();
        when(findListUseCase.findTodayLists(ADMIN_ID)).thenReturn(List.of(lista()));

        mvc.perform(get("/api/lists/today").with(admin()))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data[0].myTripTime").doesNotExist());
    }

    // Caso do teste acessoAListaDaRota().
    private void alunoNaoLeAListaDeUmaRotaQueNaoEDele() throws Exception {
        when(routeMemberRepository.existsByUserIdAndRouteId(STUDENT_ID, ROUTE_ID))
                .thenReturn(false);
        when(findListUseCase.findById(LIST_ID)).thenReturn(lista());

        mvc.perform(get("/api/lists/{id}", LIST_ID).with(student()))
                .andExpect(status().isForbidden());
    }

    // Caso do teste acessoAListaDaRota().
    private void alunoDaRotaLeAListaNormalmente() throws Exception {
        when(findListUseCase.findById(LIST_ID)).thenReturn(lista());

        mvc.perform(get("/api/lists/{id}", LIST_ID).with(student()))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.routeName").value("Rota Universitária"));
    }

    // Caso do teste acessoAListaDaRota().
    private void oAdminLeQualquerLista() throws Exception {
        when(routeMemberRepository.existsByUserIdAndRouteId(ADMIN_ID, ROUTE_ID))
                .thenReturn(false);
        when(findListUseCase.findById(LIST_ID)).thenReturn(lista());

        mvc.perform(get("/api/lists/{id}", LIST_ID).with(admin()))
                .andExpect(status().isOk());
    }

    @Test
    void naoBuscaOUsuarioUmaVezPorLista() throws Exception {
        rotaComDuasInstituicoes();
        when(findListUseCase.findTodayLists(STUDENT_ID))
                .thenReturn(List.of(lista(), lista(), lista()));

        mvc.perform(get("/api/lists/today").with(student()))
                .andExpect(status().isOk());

        verify(userRepository, org.mockito.Mockito.times(1)).findById(STUDENT_ID);
    }

    // Caso do teste situacaoDaListaNaResposta().
    private void respostaMarcaVencidaComoFechada() throws Exception {
        when(findListUseCase.findTodayLists(STUDENT_ID)).thenReturn(List.of(lista()));

        mvc.perform(get("/api/lists/today").with(student()))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data[0].acceptingEntries").value(false));
    }

    /** Aberta pelo admin depois do horário (manualOverride): o app tem que mostrar o botão de entrar. */
    // Caso do teste situacaoDaListaNaResposta().
    private void respostaMarcaReabertaComoAceitando() throws Exception {
        DailyList reaberta = lista();
        reaberta.setManualOverride(true);
        when(findListUseCase.findTodayLists(STUDENT_ID)).thenReturn(List.of(reaberta));

        mvc.perform(get("/api/lists/today").with(student()))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data[0].acceptingEntries").value(true));
    }

    @Test
    void veiculoPropostoNaLista() throws Exception {
        listaAbertaNaoTrazVeiculoProposto();
        novoCaso();
        listaFechadaTrazOVeiculoPropostoDoRelatorio();
        novoCaso();
        relatorioComJsonQuebradoNaoDerrubaATela();
        novoCaso();
        listaAbertaJaTrazOVeiculoRecomendado();
        novoCaso();
        aRecomendacaoAcompanhaOTotalDeConfirmados();
        novoCaso();
        frotaInsuficienteAparaceComoFaltaDeLugar();
        novoCaso();
        listaAbertaPropoeVeiculoPeloMaiorSentido();
        novoCaso();
        semConfirmadoNaoRecomendaVeiculo();
    }

    @Test
    void alunoDesativado() throws Exception {
        alunoDesativadoNaoEntraNaListaDoDia();
        novoCaso();
        alunoDesativadoNaoLeAListaDeHoje();
        novoCaso();
        alunoAtivoSegueEntrandoPeloTokenReal();
    }

    @Test
    void tempoDeViagemNoCard() throws Exception {
        oCardTrazOTempoAteAInstituicaoDoAluno();
        novoCaso();
        semTempoCalculadoOCampoVemNulo();
        novoCaso();
        oAdminNaoTemTempoDeViagem();
    }

    @Test
    void acessoAListaDaRota() throws Exception {
        alunoNaoLeAListaDeUmaRotaQueNaoEDele();
        novoCaso();
        alunoDaRotaLeAListaNormalmente();
        novoCaso();
        oAdminLeQualquerLista();
    }

    @Test
    void criacaoDaLista() throws Exception {
        criarListaEDoAdmin();
        novoCaso();
        adminCriaListaERecebeAListaCriada();
        novoCaso();
        criarListaRepassaOMotivo();
        novoCaso();
        listaExistenteNoMesmoDiaDevolve409();
    }

    @Test
    void situacaoDaListaNaResposta() throws Exception {
        respostaMarcaVencidaComoFechada();
        novoCaso();
        respostaMarcaReabertaComoAceitando();
    }

    @Test
    void emailDosInscritos() throws Exception {
        alunoVeQuemEmbarcaMasNaoOEmailDeNinguem();
        novoCaso();
        adminContinuaRecebendoOEmailDosInscritos();
        novoCaso();
        corpoDaListaNaoCarregaEmailNenhumParaAluno();
    }

    /** Volta ao estado de um teste novo: o caso seguinte não herda mocks nem estado. */
    private void novoCaso() throws Exception {
        org.mockito.Mockito.reset(findListUseCase, addEntryUseCase, removeEntryUseCase, listEntryRepository, userRepository, vehicleRepository, institutionRepository, reportRepository, objectMapper, manageStopsUseCase, manageDailyListUseCase, enrollByAdminUseCase, routeMemberRepository);
        setUp();
    }
}
