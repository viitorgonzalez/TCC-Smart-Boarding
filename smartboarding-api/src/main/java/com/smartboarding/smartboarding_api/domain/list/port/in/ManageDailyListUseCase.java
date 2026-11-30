package com.smartboarding.smartboarding_api.domain.list.port.in;

import com.smartboarding.smartboarding_api.domain.list.entity.DailyList;
import com.smartboarding.smartboarding_api.domain.list.entity.ListStatus;

import java.time.LocalDate;
import java.util.List;
import java.util.UUID;

public interface ManageDailyListUseCase {
    List<DailyList> findByDate(LocalDate date);
    /// [reason] só é exigido (e usado) quando a lista é de hoje e já passou
    /// do horário de fechamento da rota: aí vale como abertura fora do horário.
    DailyList create(UUID routeId, LocalDate date, String reason);
    DailyList setStatus(UUID listId, ListStatus status, String reason);
    void delete(UUID listId);
}
