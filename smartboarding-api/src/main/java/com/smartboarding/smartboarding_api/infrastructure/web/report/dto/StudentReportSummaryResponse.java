package com.smartboarding.smartboarding_api.infrastructure.web.report.dto;

import java.time.LocalDate;
import java.util.UUID;

/// Item da lista de relatórios do aluno (RF16). Sem nenhum dado pessoal.
public record StudentReportSummaryResponse(UUID id, LocalDate listDate, String routeName,
                                           int totalEntries) {}
